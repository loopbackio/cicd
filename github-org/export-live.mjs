// SPDX-FileCopyrightText: LoopBack Contributors
// SPDX-License-Identifier: MIT

// Writes data/teams.json and data/npm-publish.json from what is live on GitHub.
// Only reads from GitHub. Needs Node.js 18+ and the same GITHUB_APP_* variables
// as OpenTofu (see README.md).
//
// The files are meant to be public, so secret teams and private repositories are
// left out. Their names are only printed to the terminal.
import {createSign} from 'node:crypto';
import {mkdir, writeFile} from 'node:fs/promises';

const ORG = 'loopbackio';
const API =
  process.env.GITHUB_BASE_URL?.replace(/\/$/, '') ?? 'https://api.github.com';
const RANK = ['pull', 'triage', 'push', 'maintain', 'admin'];
const ROLE_TO_PERMISSION = {read: 'pull', write: 'push'};

// Trades the App's private key for a token that expires after an hour.
async function installationToken() {
  const {
    GITHUB_APP_ID: appId,
    GITHUB_APP_INSTALLATION_ID: installationId,
    GITHUB_APP_PEM_FILE: pem,
  } = process.env;
  if (!appId || !installationId || !pem) {
    throw new Error('Set the GITHUB_APP_* variables first (see README.md).');
  }
  const encode = value =>
    Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const claims = {iat: now - 60, exp: now + 300, iss: appId};
  const unsigned = `${encode({alg: 'RS256', typ: 'JWT'})}.${encode(claims)}`;
  const signature = createSign('RSA-SHA256')
    .update(unsigned)
    .sign(pem.replaceAll('\\n', '\n'), 'base64url');
  const res = await fetch(
    `${API}/app/installations/${installationId}/access_tokens`,
    {
      method: 'POST',
      headers: {
        accept: 'application/vnd.github+json',
        authorization: `Bearer ${unsigned}.${signature}`,
      },
    },
  );
  if (!res.ok) {
    throw new Error(`App sign-in failed: ${res.status} ${await res.text()}`);
  }
  return (await res.json()).token;
}

const token = await installationToken();

async function get(path, {optional = false} = {}) {
  const res = await fetch(`${API}/${path}`, {
    headers: {
      accept: 'application/vnd.github+json',
      authorization: `Bearer ${token}`,
      'x-github-api-version': '2022-11-28',
    },
  });
  if (optional && res.status === 404) return undefined;
  if (!res.ok)
    throw new Error(`GET ${path}: ${res.status} ${await res.text()}`);
  return res.json();
}

async function getAll(path) {
  const items = [];
  for (let page = 1; ; page++) {
    const batch = await get(
      `${path}${path.includes('?') ? '&' : '?'}per_page=100&page=${page}`,
    );
    items.push(...batch);
    if (batch.length < 100) return items;
  }
}

// REST also lists members of child teams. This asks for direct members only,
// which is what the GitHub provider compares against.
const MEMBERS_QUERY = `query($org: String!, $slug: String!, $after: String) {
  organization(login: $org) {
    team(slug: $slug) {
      members(membership: IMMEDIATE, first: 100, after: $after) {
        edges { role node { login } }
        pageInfo { hasNextPage endCursor }
      }
    }
  }
}`;

async function directMembers(slug) {
  const members = {};
  for (let after = null; ; ) {
    const res = await fetch(`${API}/graphql`, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${token}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({
        query: MEMBERS_QUERY,
        variables: {org: ORG, slug, after},
      }),
    });
    const body = await res.json();
    const page = body.data?.organization?.team?.members;
    if (!page)
      throw new Error(
        `Members of ${slug}: ${res.status} ${JSON.stringify(body.errors ?? body)}`,
      );
    for (const {role, node} of page.edges)
      members[node.login] = role.toLowerCase();
    if (!page.pageInfo.hasNextPage) return members;
    after = page.pageInfo.endCursor;
  }
}

const sorted = object =>
  Object.fromEntries(
    Object.entries(object).sort(([a], [b]) => (a < b ? -1 : 1)),
  );

const allTeams = await getAll(`orgs/${ORG}/teams`);
const liveTeams = allTeams.filter(team => team.privacy !== 'secret');
const privateRepositories = new Set();
const teams = {};
for (const team of liveTeams) {
  const repositories = {};
  for (const repo of await getAll(`orgs/${ORG}/teams/${team.slug}/repos`)) {
    if (repo.private) {
      privateRepositories.add(repo.name);
      continue;
    }
    repositories[repo.name] =
      ROLE_TO_PERMISSION[repo.role_name] ?? repo.role_name;
  }
  teams[team.slug] = {
    id: String(team.id),
    name: team.name,
    description: team.description ?? '',
    privacy: team.privacy,
    notification_setting: team.notification_setting ?? 'notifications_enabled',
    parent: team.parent?.slug ?? null,
    members: sorted(await directMembers(team.slug)),
    repositories: sorted(repositories),
  };
}

// GitHub also lists a parent team's repositories under its children. Leave out
// what a child only has through a parent.
const ancestors = slug => {
  const chain = [];
  for (let p = teams[slug].parent; p; p = teams[p]?.parent) chain.push(p);
  return chain;
};
const exported = structuredClone(teams);
for (const slug of Object.keys(teams)) {
  for (const parent of ancestors(slug)) {
    if (!teams[parent]) continue;
    for (const [repo, permission] of Object.entries(
      teams[parent].repositories,
    )) {
      const own = exported[slug].repositories[repo];
      if (own && RANK.indexOf(own) <= RANK.indexOf(permission))
        delete exported[slug].repositories[repo];
    }
  }
}

const environment = await get(
  `repos/${ORG}/loopback-next/environments/npm-publish`,
  {optional: true},
);
const branchPolicies = {};
if (environment?.deployment_branch_policy?.custom_branch_policies) {
  const page = await get(
    `repos/${ORG}/loopback-next/environments/npm-publish/deployment-branch-policies?per_page=100`,
  );
  for (const policy of page.branch_policies) {
    if ((policy.type ?? 'branch') === 'branch')
      branchPolicies[policy.name] = policy.id;
  }
}

await mkdir(new URL('data/', import.meta.url), {recursive: true});
const write = (name, value) =>
  writeFile(
    new URL(`data/${name}`, import.meta.url),
    JSON.stringify(value, null, 2) + '\n',
  );
await write('teams.json', sorted(exported));
await write('npm-publish.json', {
  exists: environment !== undefined,
  branch_policies: branchPolicies,
});

const secretTeams = allTeams
  .filter(team => team.privacy === 'secret')
  .map(team => team.slug);
console.log(`Exported ${liveTeams.length} teams.`);
console.log(
  `The npm-publish environment ${environment ? 'exists' : 'does not exist yet'}.`,
);
if (secretTeams.length)
  console.log(`Left out secret teams: ${secretTeams.join(', ')}`);
if (privateRepositories.size)
  console.log(
    `Left out private repositories: ${[...privateRepositories].join(', ')}`,
  );

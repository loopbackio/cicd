<!--
    SPDX-FileCopyrightText: LoopBack Contributors
    SPDX-License-Identifier: MIT
-->

# loopbackio org as code: OpenTofu pilot

This folder describes part of the loopbackio GitHub org in files and previews
the difference between those files and GitHub. The pilot covers:

| File             | What it manages                                                     |
| ---------------- | ------------------------------------------------------------------- |
| `teams.tf`       | Teams, their direct members and their repository access             |
| `npm-publish.tf` | The `npm-publish` environment on loopback-next, limited to `master` |
| `rulesets.tf`    | The two release tag rulesets on loopback-next                       |

**This is preview only. Do not run `tofu apply`.** The read-only GitHub App
below means GitHub would refuse the changes even if you did.

## Run the preview

1. [Install OpenTofu](https://opentofu.org/docs/intro/install/) 1.10 or later.
   You also need Node.js 18 or later.
2. As an org owner,
   [create a GitHub App](https://github.com/organizations/loopbackio/settings/apps/new)
   owned by loopbackio. Turn off the webhook, and give it only these
   permissions, all read-only:
   - Repository: **Actions** (for the environment) and **Metadata**
   - Organization: **Members**
3. Install the App on loopbackio with access to all repositories, then generate
   a private key. Keep the key out of this repository.
4. Run the commands below. The App ID is on the App's settings page. The
   installation ID is the number at the end of the address of the installation's
   settings page.

   ```sh
   export GITHUB_APP_ID=123456
   export GITHUB_APP_INSTALLATION_ID=12345678
   export GITHUB_APP_PEM_FILE="$(cat path/to/private-key.pem)" # the contents
   node export-live.mjs # writes data/teams.json and data/npm-publish.json
   tofu init
   tofu plan
   ```

5. To include the `npm-publish` environment, choose who can approve a publish.
   Use team names as they appear in `data/teams.json`:

   ```sh
   tofu plan -var 'npm_publish_reviewers={"teams":["some-team"]}'
   ```

   Self-approval is blocked by default, so pick a team with at least two active
   people or add `-var npm_publish_prevent_self_review=false`.

## Read the result

Before `data/teams.json` exists, only the two rulesets show. After the export,
teams should show as imports with no changes. Two results are expected:

- **Both rulesets show `+ bypass_actors`.** This is not a real difference.
  GitHub
  [hides the bypass list](https://docs.github.com/en/rest/repos/rules#get-a-repository-ruleset)
  from anyone who cannot edit the ruleset, including this App. The list in
  `rulesets.tf` was copied from GitHub on 2026-12-22 using admin access.
- **`npm-publish` shows as two additions** if the environment does not exist
  yet.

Anything else is a real difference.

## Limits

- The preview only compares what is in the files. A team or ruleset that someone
  adds by hand does not show up. For teams, run `export-live.mjs` again and
  compare `teams.json` with the previous copy.
- Branch protection on `master` is not covered. It uses GitHub's older branch
  protection, which
  [security #38](https://github.com/loopbackio/security/issues/38) plans to
  replace.
- Organization owners and members are not covered yet.
- Secret teams and private repositories are left out of the export, because this
  repository is public. The files in `data/` do show team members, including
  people who keep their organization membership private.
- The state file is ignored by Git. It can hold more than the config does.

## Applying changes later

Create a second App for that, with its key stored only in the environment that
requires approval. Do not give this App write access: whoever holds its key gets
every permission the App has.

## Before the first commit of `data/`

Read `data/teams.json` before pushing it. Also commit the `.terraform.lock.hcl`
that `tofu init` creates, so that everyone uses the same provider build.

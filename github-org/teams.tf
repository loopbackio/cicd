# SPDX-FileCopyrightText: LoopBack Contributors
# SPDX-License-Identifier: MIT

# Teams, their direct members and their repository access.
#
# data/teams.json is written once by export-live.mjs and then edited by hand.
# Each entry is imported, so an unedited file previews as "no changes". Until
# the file exists, no teams are managed.

locals {
  teams_file = "${path.module}/data/teams.json"
  teams      = fileexists(local.teams_file) ? jsondecode(file(local.teams_file)) : {}

  # The provider needs at least one member, so an empty team's membership is not
  # managed.
  teams_with_members = { for slug, team in local.teams : slug => team if length(team.members) > 0 }

  team_repositories = merge([
    for slug, team in local.teams : {
      for repo, permission in team.repositories : "${slug}:${repo}" => {
        slug       = slug
        repository = repo
        permission = permission
      }
    }
  ]...)
}

resource "github_team" "this" {
  for_each = local.teams

  name                 = each.value.name
  description          = each.value.description
  privacy              = each.value.privacy
  notification_setting = each.value.notification_setting
  parent_team_id       = each.value.parent == null ? null : local.teams[each.value.parent].id

  # Deleting a team also deletes its repository access, so make it deliberate.
  lifecycle {
    prevent_destroy = true
  }
}

# Authoritative: anyone in the team but not in teams.json shows up for removal.
resource "github_team_members" "this" {
  for_each = local.teams_with_members

  team_slug = each.key

  dynamic "members" {
    for_each = each.value.members
    content {
      username = lower(members.key) # the provider reports logins in lower case
      role     = members.value
    }
  }
}

resource "github_team_repository" "this" {
  for_each = local.team_repositories

  team_id    = local.teams[each.value.slug].id
  repository = each.value.repository
  permission = each.value.permission
}

import {
  for_each = local.teams
  to       = github_team.this[each.key]
  id       = each.value.id
}

import {
  for_each = local.teams_with_members
  to       = github_team_members.this[each.key]
  id       = each.key
}

import {
  for_each = local.team_repositories
  to       = github_team_repository.this[each.key]
  id       = "${local.teams[each.value.slug].id}:${each.value.repository}"
}

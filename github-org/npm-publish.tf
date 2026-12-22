# SPDX-FileCopyrightText: LoopBack Contributors
# SPDX-License-Identifier: MIT

# The npm-publish environment that gates publishing from loopback-next.
#
# If it already exists it is imported, and the preview shows how it differs
# from the settings below. If not, the preview shows it as an addition.

locals {
  npm_publish_file    = "${path.module}/data/npm-publish.json"
  npm_publish_live    = fileexists(local.npm_publish_file) ? jsondecode(file(local.npm_publish_file)) : { exists = false, branch_policies = {} }
  npm_publish_managed = var.npm_publish_reviewers != null
  npm_publish_branch  = "master"
}

resource "github_repository_environment" "npm_publish" {
  count = local.npm_publish_managed ? 1 : 0

  repository          = "loopback-next"
  environment         = "npm-publish"
  can_admins_bypass   = false
  prevent_self_review = var.npm_publish_prevent_self_review

  reviewers {
    teams = [for slug in var.npm_publish_reviewers.teams : local.teams[slug].id]
    users = var.npm_publish_reviewers.users
  }

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

# Only master may publish.
resource "github_repository_environment_deployment_policy" "npm_publish" {
  count = local.npm_publish_managed ? 1 : 0

  repository     = "loopback-next"
  environment    = github_repository_environment.npm_publish[0].environment
  branch_pattern = local.npm_publish_branch
}

import {
  for_each = local.npm_publish_managed && local.npm_publish_live.exists ? toset(["npm-publish"]) : toset([])
  to       = github_repository_environment.npm_publish[0]
  id       = "loopback-next:npm-publish"
}

import {
  for_each = local.npm_publish_managed ? toset([
    for branch, id in local.npm_publish_live.branch_policies : tostring(id) if branch == local.npm_publish_branch
  ]) : toset([])
  to = github_repository_environment_deployment_policy.npm_publish[0]
  id = "loopback-next:npm-publish:${each.value}"
}

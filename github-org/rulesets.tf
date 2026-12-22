# SPDX-FileCopyrightText: LoopBack Contributors
# SPDX-License-Identifier: MIT

# The two rulesets on loopback-next today, copied from GitHub on 2026-12-22.
# They protect release tags such as @loopback/core@7.0.0.
#
# Together: maintainers and admins can create a release tag, but only admins
# can move or delete one, because moving a tag has to pass both rulesets.
#
# Branch protection on master is not here. It still uses the older branch
# protection feature, which https://github.com/loopbackio/security/issues/38
# plans to replace with rulesets.

locals {
  # Repository role IDs are fixed by GitHub.
  role_maintain = 2
  role_admin    = 5
}

resource "github_repository_ruleset" "loopback_next_tag_create" {
  repository  = "loopback-next"
  name        = "Auto-imported tag create protections"
  target      = "tag"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/tags/@loopback/*@*"]
      exclude = []
    }
  }

  rules {
    creation = true
    update   = true
  }

  bypass_actors {
    actor_type  = "OrganizationAdmin"
    bypass_mode = "always"
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_maintain
    bypass_mode = "always"
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_admin
    bypass_mode = "always"
  }
}

resource "github_repository_ruleset" "loopback_next_tag_delete" {
  repository  = "loopback-next"
  name        = "Auto-imported tag delete protections"
  target      = "tag"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/tags/@loopback/*@*"]
      exclude = []
    }
  }

  rules {
    update   = true
    deletion = true
  }

  bypass_actors {
    actor_type  = "OrganizationAdmin"
    bypass_mode = "always"
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_admin
    bypass_mode = "always"
  }
}

import {
  to = github_repository_ruleset.loopback_next_tag_create
  id = "loopback-next:1609651"
}

import {
  to = github_repository_ruleset.loopback_next_tag_delete
  id = "loopback-next:1609652"
}

# SPDX-FileCopyrightText: LoopBack Contributors
# SPDX-License-Identifier: MIT

terraform {
  # 1.10 is the first release with S3-native state locking, which the real
  # backend will need.
  required_version = ">= 1.10"

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
  }

  # No backend block: the pilot uses local state, which .gitignore excludes.
}

# Signs in as a GitHub App, using the GITHUB_APP_* environment variables. For the
# pilot the App must be read-only, so that even a mistaken `tofu apply` cannot
# change GitHub. The empty block makes a missing variable an error, instead of
# falling back to someone's personal token.
provider "github" {
  owner = "loopbackio"

  app_auth {}
}

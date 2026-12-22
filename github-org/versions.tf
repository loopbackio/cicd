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

# The token comes from the GITHUB_TOKEN environment variable. For the pilot it
# must be read-only, so that even a mistaken `tofu apply` cannot change GitHub.
provider "github" {
  owner = "loopbackio"
}

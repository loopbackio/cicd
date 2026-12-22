# SPDX-FileCopyrightText: LoopBack Contributors
# SPDX-License-Identifier: MIT

variable "npm_publish_reviewers" {
  description = <<-EOT
    Who may approve npm publishing from loopback-next, as team slugs from
    data/teams.json and/or numeric GitHub user IDs. GitHub allows six in total,
    and one approval is enough. Leave as null to keep the environment out of
    the preview.
  EOT
  type = object({
    teams = optional(set(string), [])
    users = optional(set(number), [])
  })
  default = null

  # An environment without reviewers would let every publish run unapproved.
  validation {
    condition = var.npm_publish_reviewers == null ? true : (
      length(var.npm_publish_reviewers.teams) + length(var.npm_publish_reviewers.users) >= 1 &&
      length(var.npm_publish_reviewers.teams) + length(var.npm_publish_reviewers.users) <= 6
    )
    error_message = "Give between one and six reviewers, or null."
  }
}

variable "npm_publish_prevent_self_review" {
  description = "Stop whoever started a publish from approving it. Needs at least two active reviewers, or releases get stuck."
  type        = bool
  default     = true
}

variable "location" {
  type        = string
  description = "Azure region for bootstrap resources."
  default     = "eastus"
}

variable "github_org" {
  type        = string
  description = "GitHub organization or user that owns the repository."
}

variable "github_repo" {
  type        = string
  description = "GitHub repository name (without the org prefix)."
}

variable "project_name" {
  type        = string
  description = "Short project name used in resource names."
  default     = "azurehello"
}

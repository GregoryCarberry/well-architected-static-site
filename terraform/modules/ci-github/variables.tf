variable "project_name" { type = string }
variable "repo_full_name" {
  type = string
  validation {
    condition     = var.repo_full_name == "GregoryCarberry/well-architected-static-site"
    error_message = "The deployment role is restricted to the intended repository."
  }
}
variable "site_bucket_arn" { type = string }
variable "cloudfront_distribution_arn" { type = string }
variable "tags" { type = map(string) }

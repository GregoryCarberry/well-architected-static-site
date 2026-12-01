variable "project_name" {
  type        = string
  default     = "wa-static-site"
  description = "Name prefix for resources."
}

variable "region" {
  type        = string
  default     = "eu-west-2"
  description = "Primary region for S3 and general resources."
}

# Minimal WAF switch (leave true; can be toggled off if needed)
# Retained interface; WAF is currently always instantiated and this input is not wired.
# tflint-ignore: terraform_unused_declarations
variable "enable_waf" {
  type    = bool
  default = true
}

variable "github_owner" {
  description = "GitHub org/user that owns the repo (e.g., GregoryCarberry)"
  type        = string
}

variable "github_repo" {
  description = "Repo name (e.g., well-architected-static-site)"
  type        = string
}

# Retained interface for deployment documentation; the trust policy currently fixes main explicitly.
# tflint-ignore: terraform_unused_declarations
variable "github_branch" {
  description = "Branch that can deploy (e.g., main)"
  type        = string
  default     = "main"
}

variable "enable_custom_domain" {
  description = "Enable ACM + custom domain wiring"
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Root domain (e.g., example.com) that lives in Route 53"
  type        = string
}

# Retained legacy interface; the active budget uses budget_limit instead.
# tflint-ignore: terraform_unused_declarations
variable "budget_amount" {
  description = "Legacy monthly budget input; the active budget uses budget_limit in USD."
  type        = number
  default     = 3
}

# Retained legacy interface; the active budget resource is configured in USD.
# tflint-ignore: terraform_unused_declarations
variable "budget_currency" {
  description = "Legacy budget currency input; the active budget resource is configured in USD."
  type        = string
  default     = "USD"
}

variable "budget_email" {
  description = "Email addresses to notify for budget alerts"
  type        = list(string)
  default     = ["Carberry.GJ@gmail.com"] # change/add as you like
}

variable "budget_limit" {
  description = "Monthly cost budget amount (USD; the budget resource uses USD)."
  type        = number
  default     = 5
}

variable "price_class" {
  description = "CloudFront price class."
  type        = string
  default     = "PriceClass_100"
}

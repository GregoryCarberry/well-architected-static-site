# AI Agent Instructions for Well-Architected Static Site

This project implements a well-architected static website hosting solution on AWS using Terraform. Below are key patterns and conventions to follow when working with this codebase.

## Architecture Overview

- **Component Structure**:
  - `site/`: Contains static website files (HTML/CSS/JS)
  - `terraform/`: IaC for AWS infrastructure
    - Private S3 website origin in `eu-west-2` (configurable through `var.region`)
    - CloudFront distribution with Origin Access Control (OAC)
    - WAFv2 with managed rules in `us-east-1`; WAF is currently always instantiated
    - Dedicated WAF Firehose logs bucket in `us-east-1`

## Infrastructure Patterns

### AWS Resource Naming
- Resources follow `${var.project_name}-resource-${account_id}` pattern
- Example: S3 bucket naming in `terraform/main.tf`: `${var.project_name}-site-${data.aws_caller_identity.current.account_id}`

### Multi-Region Setup
- Primary region (configurable, default: eu-west-2): S3 and general resources
- us-east-1: Global services (CloudFront/WAF)
- Use appropriate provider blocks when adding global resources:
  ```terraform
  provider "aws" {
    alias  = "us_east_1"
    region = "us-east-1"
  }
  ```

### Security Patterns
1. S3 Bucket:
   - Always private with public access blocked
   - Versioning enabled for the website bucket; log-bucket versioning is an intentional cost-conscious exception
2. CloudFront:
   - Uses Origin Access Control (OAC) for S3 access
   - No direct S3 access allowed
3. WAF:
   - Always instantiated by the current root module; `enable_waf` is a retained but inactive configuration interface
   - Uses AWS managed rule sets:
     - AWSManagedRulesCommonRuleSet
     - AWSManagedRulesKnownBadInputsRuleSet

## Development Workflow

### Local Development
1. Preview the static site through a local HTTP server:
   ```bash
   python3 -m http.server 8770 --directory site
   ```
2. Edit static content in `site/` directory
3. From the repository root, validate Terraform without a backend:
   ```bash
   cd terraform
   terraform fmt -check -diff -recursive
   terraform init -backend=false -input=false -lockfile=readonly
   terraform validate
   ```
4. From the repository root, run the pinned validation tools with the repository configuration:
   ```bash
   REPO_ROOT="$(pwd)"
   cd "$REPO_ROOT/terraform"
   tflint --init --config="$REPO_ROOT/.tflint.hcl"
   tflint --recursive --config="$REPO_ROOT/.tflint.hcl"
   cd "$REPO_ROOT"
   actionlint -shellcheck= -pyflakes= .github/workflows/ci.yml .github/workflows/infra.yml .github/workflows/deploy.yml
   ```

### Deployment
1. Infrastructure changes require the manual-dispatch `infra` workflow from `main`, `confirm_plan: true`, and a separate `auto_apply: true` consent.
2. Content deployment requires the manual-dispatch `deploy` workflow from `main` with `confirm_deploy: true`.
3. The infrastructure provisioning role and content-deployment role are separate permission sets. The infrastructure role is supplied through `AWS_ROLE_ARN` and is not independently verified by this document; the content role is limited to state/output reads, site-bucket synchronisation/deletion and CloudFront invalidation.

## Key Files
- `terraform/main.tf`: Core infrastructure definition
- `terraform/variables.tf`: Configuration variables with defaults
- `site/index.html`: Static showcase page
- `site/assets/style.css`: External website styles

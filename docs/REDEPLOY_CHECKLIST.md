# 🚀 AWS Well-Architected Static Site — Redeploy Checklist

Use this to rebuild the project with **remote state (S3 + DynamoDB)**, an optional **custom domain**, configured **security headers**, and the documented WAF/S3 logging paths. CloudFront standard logging v2 remains deferred.

---

## 1) Pre-checks

1. **AWS CLI auth**
   ```bash
   aws sts get-caller-identity
   ```
   Confirm Account ID prints.

2. **Repo secrets**
   - `AWS_REGION = eu-west-1`
   - `AWS_ROLE_ARN` must identify the separately authorised infrastructure provisioning role used by the `infra` workflow. Its actual identity has not been independently verified here; do not substitute the content-deployment role.

3. **terraform.auto.tfvars present**
   ```hcl
   enable_custom_domain = true
   domain_name          = "gjcarberry.uk"
   github_owner  = "GregoryCarberry"
   github_repo   = "well-architected-static-site"
   github_branch = "main"
   ```

4. **Backend exists (created once)**
   - S3 bucket: `wa-static-site-tfstate-412717960006`
   - DynamoDB table: `wa-static-site-tf-locks`

---

## 2) Init + Apply

From the `terraform/` folder:
```bash
terraform init -reconfigure
terraform plan
# Apply only after reviewing the plan and confirming the intended change.
```

Terraform will create:
- S3 **site** bucket (private, versioned)
- CloudFront distribution (OAC) using your **ACM cert** and **aliases** (`gjcarberry.uk`, `www.gjcarberry.uk`)
- WAF ACL (AWS managed rules)
- CloudFront **Response Headers Policy** (HSTS, XFO, XCTO, Referrer-Policy, Permissions-Policy)
- S3 server access logging for the site bucket and WAF Firehose delivery to the dedicated WAF logs bucket. CloudFront standard logging v2 is not enabled by the current configuration.
- IAM deploy role + policy for GitHub OIDC

Infrastructure provisioning and content deployment use separate permission sets. The infrastructure workflow receives its provisioning role through `AWS_ROLE_ARN`; its ARN is intentionally not claimed as independently verified here. The content-deployment role created by the `ci_github` module is limited to read-only state/output access, site-bucket synchronisation/deletion and CloudFront invalidation. Do not substitute one role for the other or broaden the content role.

Outputs to note:
```bash
terraform output
# bucket_name, cloudfront_domain_name, cloudfront_distribution_id
```

---

## 3) Deploy site content (CI/CD)

Trigger GitHub Actions only after review:
- GitHub → **Actions → deploy → Run workflow** on `main` with the explicit deployment confirmation.
- Commits and merges do not auto-trigger AWS deployment.

Verify:
```bash
curl -I https://gjcarberry.uk
```
You should see `200` and the configured headers such as `strict-transport-security`, `x-frame-options`, `x-content-type-options`, `referrer-policy`, and `permissions-policy`. CSP is not currently defined in Terraform.

---

## 4) Confirm the documented logging paths (after a bit of traffic)

S3 server access logging and WAF Firehose delivery are configured resources. CloudFront standard logging v2 remains deferred, so the `cloudfront/` prefix must not be treated as verified CloudFront delivery without a separate live check.

---

## 5) Daily workflow tips

- **Pause (end of day)**: follow `CLEANUP_CHECKLIST.md` — review `terraform plan -destroy`, confirm the account and exact data-loss targets, then run `terraform destroy` interactively.
- **Resume (next day)**: `terraform init -reconfigure` → review `terraform plan` → apply only after approval → trigger **deploy** manually with its confirmation input.

> The refreshed site uses external CSS and no inline script or style. A restrictive CSP was tested locally for compatibility, but no CSP directive is currently deployed by the checked-in Terraform.

**Last documentation refresh:** 2026-12-01

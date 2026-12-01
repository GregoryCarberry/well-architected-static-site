# AWS Architecture Lab

An AWS static-site architecture demonstration built with Terraform and GitHub Actions. It focuses on practical security controls, reproducible validation, explicit deployment consent and cost-conscious design decisions.

This repository is a portfolio project. Local configuration and documentation checks are reproducible; hosted GitHub Actions runs and live AWS behaviour are not assumed to be verified by the repository alone.

## Architecture

- Private Amazon S3 origin in `eu-west-2`, protected with S3 Block Public Access, ownership controls, encryption and CloudFront Origin Access Control.
- CloudFront global delivery with compression, HTTPS redirection, a WAFv2 web ACL and an ACM certificate in `us-east-1` when the custom-domain path is enabled.
- Route 53 DNS and DNS validation for the custom certificate.
- AWS WAF managed rules, including Known Bad Inputs for Log4j-related protection, with WAF logs delivered through Kinesis Data Firehose to S3.
- WAF is currently always instantiated. `enable_waf` is retained as an inactive configuration interface and does not disable the deployed WAF module.
- GitHub Actions federation through OIDC and a deployment role scoped to the site bucket, CloudFront distribution and required read-only state outputs.

See [the architecture diagram](docs/architecture_diagram_static_site.md) and [the security decisions register](docs/SECURITY_ARCHITECTURE_DECISIONS.md).

## Security and architecture boundaries

- Custom-domain CloudFront distributions use `TLSv1.2_2021`. The default CloudFront certificate path has an AWS-selected TLS policy and is not described as universal TLS 1.2 enforcement.
- The checked-in Terraform defines HSTS, frame, content-type, referrer and permissions headers. It does not currently define a Content-Security-Policy directive; CSP compatibility was tested separately with a restrictive local header.
- CloudFront standard logging v2 is deferred. Existing S3 access logging and WAF Firehose logging resources are retained, but the portfolio does not claim verified CloudFront access-log delivery.
- The active AWS Budget is configured in USD. Legacy budget inputs remain documented interfaces and are not wired to the active resource.
- Replication, log-bucket versioning and event notifications remain intentionally limited for this single-region demonstration. The rationale and Checkov dispositions are recorded in the security decisions register.

## Validation and CI

The normal validation policy is fail-closed: new findings are fatal and are not hidden with soft-fail behaviour.

- Terraform 1.11.1: recursive `fmt`, backendless readonly-lockfile `init` and `validate`.
- TFLint 0.66.0 with AWS ruleset 0.35.0: recursive module linting with the repository configuration.
- actionlint 1.7.12: all three workflows, using pinned release artifacts.
- Checkov 3.4.12: hash-locked Python dependencies, no external metadata downloads and resource-local documented exceptions only.
- The normal local policy checks pass with the accepted declaration/resource exceptions.
- The strict suppression-free Checkov scan records 19 reviewed findings. They are documented architectural trade-offs, not an indication that the general policy gate is disabled.
- Hosted post-merge Terraform CI run [46759623037](https://github.com/GregoryCarberry/well-architected-static-site/actions/runs/46759623037) passed all four jobs.

The reproducible commands and known validation limitations are in [.github/validation/README.md](.github/validation/README.md).

## Workflow and deployment safeguards

- Terraform CI validates configuration and does not deploy AWS resources.
- Infrastructure runs require manual dispatch from `main`, `confirm_plan: true` before AWS authentication/remote-state access, and a separate `auto_apply: true` opt-in for apply.
- Site deployment requires manual dispatch from `main` and `confirm_deploy: true`. A merge or push to `main` cannot automatically deploy the site.
- No local or documented result should be read as proof of a successful hosted workflow run or current live AWS deployment.

## Local website preview

The refreshed showcase is a static site with no build step or external runtime dependencies:

```bash
python3 -m http.server 8770 --directory site
```

Open <http://127.0.0.1:8770/>. The custom 404 template is available at `/404.html`.

I completed eight manual website acceptance checks covering desktop design fidelity, responsive layouts at 390px and 320px, absence of horizontal scrolling on mobile, navigation and button functionality, visible keyboard focus, usability at 200% browser zoom, and the custom 404 page.

Automated/static checks separately covered HTML structure, landmarks, heading hierarchy, link targets, colour contrast, external asset loading, whitespace and local HTTP serving. Restrictive CSP compatibility was tested separately with a simulated local response header. Automated axe-core testing remains deferred; hosted headers, live AWS delivery and deployed CSP enforcement remain unverified.

## Cost-conscious design

- CloudFront uses `PriceClass_100`.
- AWS Budgets provide monthly USD alerts.
- S3 lifecycle rules retain logs for the documented periods and abort incomplete multipart uploads.
- Firehose uses AWS-owned server-side encryption rather than introducing a customer-managed KMS key and its administration/cost.
- No additional paid observability or recovery service is required by the demonstration architecture.

## Repository structure

```text
site/                   Static website and 404 page
terraform/              Modular AWS infrastructure
.github/workflows/      Validation, guarded infrastructure and deployment workflows
docs/                   Architecture, security and operational documentation
Makefile                Local lifecycle helpers
```

## Useful documentation

- [Security and architecture decisions](docs/SECURITY_ARCHITECTURE_DECISIONS.md)
- [Validation toolchain and reproduction](.github/validation/README.md)
- [Architecture diagram](docs/architecture_diagram_static_site.md)
- [Redeployment checklist](docs/REDEPLOY_CHECKLIST.md)
- [Cleanup checklist](docs/CLEANUP_CHECKLIST.md)

## Author

Gregory John Carberry — [GitHub](https://github.com/GregoryCarberry)

Last documentation refresh: 2026-12-01

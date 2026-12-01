# Security and architecture decisions

This document records bounded portfolio-architecture decisions. It is not a substitute for live AWS verification before deployment.

The accepted exceptions below are intentionally declaration- or resource-local. They do not weaken the general CI failure policy.

## WAF

The CloudFront WAF ACL uses AWS managed Common Rule Set, IP reputation, Bot Control, and Known Bad Inputs rule groups. Known Bad Inputs supplies Log4j-related protections. Its additional capacity is accepted within the web ACL capacity budget; managed AWS rule groups do not add a separate rule-group subscription charge, but WAF request and capacity pricing still apply.

Checkov 3.4.12's `CKV2_AWS_47` additionally requires the separately named `AWSManagedRulesAnonymousIpList` group. The architecture already uses the AWS IP reputation group and does not add that redundant rule solely to satisfy the check; the exception is attached to the CloudFront distribution.

## TLS

Custom-domain distributions use `TLSv1.2_2021`. A distribution using the default CloudFront certificate cannot select that minimum protocol policy; AWS selects the default certificate security policy. The Checkov exception is therefore limited to this default-certificate path. A future production decision should require the custom-domain certificate path if universal TLS 1.2 enforcement is required.

## Logging

CloudFront standard logging remains deferred. The existing logs bucket uses `BucketOwnerEnforced`, which is incompatible with legacy CloudFront S3 logging because legacy delivery requires ACLs. Standard logging v2 should be designed separately with its delivery permissions, prefix, retention and expected S3/log-delivery costs. The existing S3 access logging and WAF Firehose logging resources remain unchanged.

## S3 retention and recovery

The regional logs bucket retains objects under `cloudfront/` for 90 days and has a separate `waf/` lifecycle rule of 30 days. WAF Firehose writes to the dedicated `us-east-1` WAF logs bucket, whose lifecycle retains WAF logs for 90 days. All lifecycle configurations abort incomplete multipart uploads after seven days without changing object retention. Replication, bucket versioning for log sinks, and event notifications remain disabled as cost-conscious choices for this single-region demonstration; the affected-resource comments document those exceptions.

## Firehose encryption

The WAF Firehose stream uses server-side encryption with an AWS-owned key. No customer-managed KMS key, key policy, rotation process or additional KMS cost is introduced.

Checkov 3.4.12's `CKV_AWS_241` requires a customer-managed CMK and is therefore excepted on this Firehose resource. `CKV_AWS_240` confirms that encryption is enabled.

## Budget interface

The active budget resource uses USD. Legacy `budget_amount` and `budget_currency` inputs are retained as interfaces but are not wired to that resource; their comments no longer imply GBP/USD account-currency ambiguity.

## Validation dispositions

Seven TFLint `terraform_unused_declarations` findings are ignored at their declarations because the inputs are retained interfaces and do not currently control deployed infrastructure. Any new unused declaration remains a CI failure.

The five accepted Checkov findings are ignored only on their affected resources: deferred CloudFront logging, WAF-log recursive logging, site lifecycle policy, and log-bucket versioning. Any new Checkov finding remains a CI failure.

The strict diagnostic scan is generated from a sanitized Terraform copy with `.checkov.yml` omitted and all inline `#checkov:skip` comments removed. Its findings are compared with this decision record; it is not the normal policy gate.

The final strict diagnostic result contains 19 expected findings and no unexpected identities:

- CloudFront: `CKV_AWS_86`, `CKV_AWS_374`, `CKV_AWS_174`, `CKV_AWS_310`, `CKV2_AWS_47`
- Firehose: `CKV_AWS_241`
- S3 event notifications: `CKV2_AWS_62` on the site, logs, and WAF-log buckets
- WAF-log access logging: `CKV_AWS_18`
- Site lifecycle: `CKV2_AWS_61`
- Log-bucket versioning: `CKV_AWS_21` on the logs and WAF-log buckets
- Replication: `CKV_AWS_144` on the site, logs, and WAF-log buckets
- KMS encryption: `CKV_AWS_145` on the site, logs, and WAF-log buckets

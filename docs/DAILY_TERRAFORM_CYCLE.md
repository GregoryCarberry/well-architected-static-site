# 🔄 Daily Terraform Cycle — Destroy / Apply

This guide covers the daily start/stop routine for the **Well-Architected Static Site** project.

This one-pager covers the quick daily start/stop routine to avoid costs while keeping remote state safe.

---

## 🕓 Morning — Review, Rebuild & Deploy

1️⃣ **Ensure backend exists and AWS CLI is authenticated**
```bash
aws sts get-caller-identity
aws s3 ls | grep tfstate
```

2️⃣ **Review and rebuild infrastructure**
```bash
cd ~/well-architected-static-site/terraform
terraform init -reconfigure
terraform plan
# Apply only after an explicit review and approval.
```

3️⃣ **Deploy site via GitHub Actions, when required**
- Open **Actions → deploy → Run workflow** on `main` and set the explicit deployment confirmation.
- A commit or merge does not automatically deploy the site.

4️⃣ **Confirm site + headers, only if a live deployment exists**
```bash
curl -I https://gjcarberry.uk
```
Look for `200 OK` and the headers configured by the CloudFront response-headers policy, such as HSTS, frame, content-type, referrer and permissions headers. CSP is not currently defined in Terraform.

CloudFront standard logging v2 is deferred; do not treat the existing logs bucket as proof that CloudFront access logs are being delivered.

---

## 🌙 Evening — Clean Up / Pause

1️⃣ **Empty S3 site + logs buckets**
Quickest via AWS Console → Buckets → select → *Empty bucket*.

2️⃣ **Destroy all runtime infra**
```bash
cd ~/well-architected-static-site/terraform
terraform plan -destroy
# Review the account, resource targets and data-loss implications.
# Run terraform destroy interactively only after explicit confirmation.
```

3️⃣ **Verify cleanup**
```bash
aws cloudfront list-distributions --query "DistributionList.Items[*].Id"
aws s3 ls | grep wa-static-site
```

> The configured S3 backend bucket and lock table stay untouched during normal runtime cleanup and preserve remote state. Confirm the account, exact resources and applicable AWS storage, request and database charges before retaining or removing them.

---

## 🧠 Notes

- `terraform.auto.tfvars` defines your domain and repo vars, so no need for flags.  
- Remote state access is available to the guarded infrastructure workflow after explicit confirmation.
- Local validation is not live AWS verification.

**Last documentation refresh:** 2026-12-01

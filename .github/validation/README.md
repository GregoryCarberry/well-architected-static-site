# Validation toolchain

CI runs independent, required-to-succeed jobs for workflow syntax, Terraform,
TFLint and Checkov. Lint/security findings intentionally fail their jobs; no
`continue-on-error` or soft-fail flags conceal the known baseline findings.

## Versions and provenance

- Terraform **1.11.1** in all three workflows. Backendless CI initialization uses
  the tracked provider lockfile in readonly mode (AWS 6.18.0, random 3.7.2).
- TFLint **0.66.0**, AWS ruleset **0.35.0**, actionlint **1.7.12**.
  `install-tools.sh` uses official `terraform-linters/tflint` and `rhysd/actionlint`
  GitHub release archives with SHA256 values verified against the published
  release checksums. CI uses the upstream TFLint binary, not the local Snap build.
  TFLint initializes its explicitly configured plugin in runner-local storage.
- Checkov **3.4.12**, Python **3.12.3**, Ubuntu **24.04 x64**. The 96-package lock
  is copied byte-for-byte from the verified Stage 1B.1C.2 baseline. Each wheel's
  SHA256 was checked against official PyPI release metadata. Installation requires
  hashes and binary wheels, preventing silent platform or dependency substitutions.
- Action pins were independently checked against GitHub Git-ref API responses and
  `git ls-remote` on **2026-12-01**:

| Action release | Commit |
| --- | --- |
| actions/checkout v4.3.1 | `34e114876b0b11c390a56381ad16ebd13914f8d5` |
| hashicorp/setup-terraform v3.1.2 | `b9cd54a3c349d3f38e8881555d616ced269862dd` |
| actions/setup-python v5.6.0 | `a26af69be951a213d495a4c3e4e4022e16d87065` |
| aws-actions/configure-aws-credentials v4.3.1 | `7474bc4690e29a8392af63c5b98e7449536d5c3a` |

## Checkov failure policy

`terraform/.checkov.yml` contains no blanket exclusions. The accepted exceptions
are resource-local `#checkov:skip` comments with reasons in the affected
Terraform resources. The normal policy scan therefore passes while preserving a
fatal exit for any finding outside those reviewed exceptions, including findings
without a severity. `--skip-download` disables external metadata and integration
downloads, and external Terraform module downloads are disabled.

The strict diagnostic scan is separate from the policy gate. It copies reviewed
Terraform configuration to a temporary sanitized directory, omits
`terraform/.checkov.yml`, removes every inline `#checkov:skip` line, and runs the
same pinned Checkov command. Its finding identities are compared with the
documented architectural exceptions; unexpected identities are not suppressed.
The accepted final diagnostic identity set contains 19 findings, covering the
documented logging, TLS, single-origin, encryption, replication, notification,
versioning, lifecycle, and WAF-rule compatibility decisions.

## Reproduction and limitations

Run Terraform and TFLint from `terraform/`; pass an absolute repository-root
`.tflint.hcl` path to both `tflint --init` and `tflint --recursive`. The CI
initialization step supplies the built-in GitHub Actions `GITHUB_TOKEN` only to
`tflint --init`, so GitHub release metadata requests are authenticated without
introducing a personal access token.
Run actionlint with `-shellcheck= -pyflakes=` on the three workflows: this gate
validates Actions syntax/expressions, not optional unpinned shell/Python linters.
Use a dedicated Python 3.12.3 virtual environment and install with
`pip install --index-url https://pypi.org/simple --only-binary=:all: --require-hashes -r .github/validation/checkov-requirements.lock`.

The lock is platform-specific; regenerate and review hashes explicitly for another
platform. Hosted runner image revisions and bootstrap Python/pip distribution are
not immutable images. Checksums verify artifact integrity, not vulnerability-free
software; release attestations have not been independently verified.

No GitHub runs were dispatched during local validation. The seven retained
TFLint declarations and five resource-local Checkov exceptions are documented in
`docs/SECURITY_ARCHITECTURE_DECISIONS.md`; new findings remain fatal. Deployment
and infrastructure apply still require their explicit manual opt-ins.

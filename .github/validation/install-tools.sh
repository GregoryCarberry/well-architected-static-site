#!/usr/bin/env bash
# Install official release binaries into runner-local storage; never use sudo.
set -euo pipefail

case "${1:-}" in
  actionlint)
    tool=actionlint
    archive=actionlint_1.7.12_linux_amd64.tar.gz
    url="https://github.com/rhysd/actionlint/releases/download/v1.7.12/$archive"
    checksum=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
    ;;
  tflint)
    tool=tflint
    archive=tflint_linux_amd64.zip
    url="https://github.com/terraform-linters/tflint/releases/download/v0.66.0/$archive"
    checksum=22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e
    ;;
  *) printf 'Usage: %s actionlint|tflint\n' "$0" >&2; exit 2 ;;
esac

test "$(uname -s)" = Linux
test "$(uname -m)" = x86_64
download_dir=$(mktemp -d "${RUNNER_TEMP:?}/validation-download.XXXXXX")
bin_dir="$RUNNER_TEMP/validation-bin"
mkdir -p "$bin_dir"
curl --fail --silent --show-error --location --retry 3 "$url" -o "$download_dir/$archive"
printf '%s  %s\n' "$checksum" "$download_dir/$archive" | sha256sum --check --strict
case "$tool" in
  actionlint) tar -xzf "$download_dir/$archive" -C "$download_dir" actionlint ;;
  tflint) unzip -q "$download_dir/$archive" tflint -d "$download_dir" ;;
esac
install -m 0755 "$download_dir/$tool" "$bin_dir/$tool"
printf '%s\n' "$bin_dir" >> "${GITHUB_PATH:?}"

#!/usr/bin/env bash
# teardown.sh — Destroy all AWS resources created by deploy.sh
#
# AWS credentials must be exported before running.

set -euo pipefail

: "${AWS_ACCESS_KEY_ID:?AWS credentials not set}"
: "${AWS_SECRET_ACCESS_KEY:?AWS credentials not set}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Destroying AWS resources..."
cd "$ROOT_DIR/terraform"
terraform destroy -auto-approve

echo "==> Done. All resources removed."

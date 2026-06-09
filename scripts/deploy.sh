#!/usr/bin/env bash
# deploy.sh — Provision and configure the Minecraft server end-to-end
#
# Required environment variables:
#   KEY_PAIR_NAME   Name of your EC2 key pair in AWS (e.g. minecraft-key)
#   KEY_PATH        Local path to the matching .pem file (e.g. ~/Downloads/minecraft-key.pem)
#
# AWS credentials must also be exported:
#   AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN
#
# Usage:
#   export KEY_PAIR_NAME=minecraft-key
#   export KEY_PATH=~/Downloads/minecraft-key.pem
#   bash scripts/deploy.sh

set -euo pipefail

: "${KEY_PAIR_NAME:?Set KEY_PAIR_NAME to your EC2 key pair name}"
: "${KEY_PATH:?Set KEY_PATH to the local path of your .pem file}"
: "${AWS_ACCESS_KEY_ID:?AWS credentials not set — export them from the Learner Lab}"
: "${AWS_SECRET_ACCESS_KEY:?AWS credentials not set}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ── Stage 1: Terraform ───────────────────────────────────────────────────────
echo ""
echo "==> [1/4] Initializing Terraform..."
cd "$ROOT_DIR/terraform"
terraform init -input=false

echo "==> [2/4] Provisioning EC2 instance and security group..."
terraform apply -auto-approve -input=false \
  -var="key_pair_name=$KEY_PAIR_NAME"

PUBLIC_IP=$(terraform output -raw public_ip)
echo "    Instance public IP: $PUBLIC_IP"

# ── Stage 2: Wait for SSH ────────────────────────────────────────────────────
echo ""
echo "==> [3/4] Waiting for SSH to become available..."
until ssh -o StrictHostKeyChecking=no \
          -o ConnectTimeout=5 \
          -o BatchMode=yes \
          -i "$KEY_PATH" \
          ubuntu@"$PUBLIC_IP" 'echo "  SSH ready"' 2>/dev/null; do
  echo "  Not ready yet, retrying in 15s..."
  sleep 15
done

# ── Stage 3: Ansible ─────────────────────────────────────────────────────────
echo ""
echo "==> [4/4] Configuring server with Ansible..."

# Generate inventory from Terraform output
cat > "$ROOT_DIR/ansible/inventory.ini" <<EOF
[minecraft]
$PUBLIC_IP ansible_user=ubuntu ansible_ssh_private_key_file=$KEY_PATH ansible_ssh_common_args='-o StrictHostKeyChecking=no'
EOF

cd "$ROOT_DIR/ansible"
ansible-playbook -i inventory.ini playbook.yml

# ── Done ─────────────────────────────────────────────────────────────────────
echo ""
echo "============================================"
echo " Minecraft server deployed successfully!"
echo " Address : $PUBLIC_IP:25565"
echo ""
echo " Verify:"
echo "   nmap -sV -Pn -p T:25565 $PUBLIC_IP"
echo "============================================"

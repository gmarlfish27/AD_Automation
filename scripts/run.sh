#!/usr/bin/env bash
# scripts/run.sh — End-to-end provisioning and DC promotion
# Usage: ./scripts/run.sh [--skip-terraform] [--skip-ansible]

set -euo pipefail

# ── Colour helpers ─────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

# ── Argument parsing ───────────────────────────────────────────────────────────
SKIP_TERRAFORM=false
SKIP_ANSIBLE=false
for arg in "$@"; do
  case $arg in
    --skip-terraform) SKIP_TERRAFORM=true ;;
    --skip-ansible)   SKIP_ANSIBLE=true ;;
    *) error "Unknown argument: $arg" ;;
  esac
done

# ── Prerequisite checks ────────────────────────────────────────────────────────
info "Checking prerequisites..."

command -v terraform  >/dev/null 2>&1 || error "terraform not found"
command -v ansible    >/dev/null 2>&1 || error "ansible not found"
command -v gcloud     >/dev/null 2>&1 || error "gcloud not found"

# Required environment variables
REQUIRED_VARS=(
  "GOOGLE_PROJECT"
  "WIN_ADMIN_PASS"
  "TSS_BASE_URL"
  "TSS_USERNAME"
  "TSS_PASSWORD"
  "TSS_SECRET_ID_DOMAIN_ADMIN"
  "TSS_SECRET_ID_DSRM"
  "TSS_SECRET_ID_LOCAL_ADMIN"
)
for var in "${REQUIRED_VARS[@]}"; do
  [[ -z "${!var:-}" ]] && error "Required environment variable not set: $var"
done

success "All prerequisites satisfied."

# ── Terraform ──────────────────────────────────────────────────────────────────
if [[ "$SKIP_TERRAFORM" == "false" ]]; then
  info "Running Terraform..."
  cd terraform

  terraform init -input=false

  terraform validate
  success "Terraform configuration is valid."

  terraform plan \
    -var="windows_admin_password=${WIN_ADMIN_PASS}" \
    -out=tfplan \
    -input=false

  terraform apply \
    -input=false \
    tfplan

  DC_IP=$(terraform output -raw dc_internal_ip)
  DC_NAME=$(terraform output -raw dc_instance_name)
  success "VM provisioned: $DC_NAME @ $DC_IP"

  cd ..
else
  warn "Skipping Terraform (--skip-terraform passed)"
  # Fall back to reading from existing state
  DC_IP=$(cd terraform && terraform output -raw dc_internal_ip 2>/dev/null || echo "")
  [[ -z "$DC_IP" ]] && error "Could not determine DC IP from Terraform state. Run without --skip-terraform first."
fi

# ── Wait for VM to fully boot ──────────────────────────────────────────────────
info "Waiting 90 seconds for Windows to finish booting..."
sleep 90

# ── Ansible ────────────────────────────────────────────────────────────────────
if [[ "$SKIP_ANSIBLE" == "false" ]]; then
  info "Installing Ansible collections..."
  cd ansible
  ansible-galaxy collection install -r requirements.yml --force

  info "Running DC promotion playbook against $DC_IP..."
  ansible-playbook playbooks/promote_dc.yml \
    --extra-vars "ansible_host=${DC_IP}" \
    --diff \
    -v

  success "DC promotion complete!"
  cd ..
else
  warn "Skipping Ansible (--skip-ansible passed)"
fi

# ── Summary ────────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}╔══════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   Deployment Complete!               ║${NC}"
echo -e "${GREEN}╠══════════════════════════════════════╣${NC}"
echo -e "${GREEN}║${NC}  DC IP:   ${DC_IP:-unknown}"
echo -e "${GREEN}║${NC}  Domain:  ${DOMAIN_NAME:-see group_vars}"
echo -e "${GREEN}╚══════════════════════════════════════╝${NC}"
echo ""
info "Run verification manually anytime with:"
echo "  cd ansible && ansible-playbook playbooks/verify_dc.yml --extra-vars \"ansible_host=${DC_IP}\""

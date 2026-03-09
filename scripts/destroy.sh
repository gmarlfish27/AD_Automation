#!/usr/bin/env bash
# scripts/destroy.sh — Tear down all Terraform-managed infrastructure
# Usage: ./scripts/destroy.sh

set -euo pipefail

RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'

echo -e "${RED}┌─────────────────────────────────────────────┐${NC}"
echo -e "${RED}│  WARNING: This will DESTROY the DC VM and   │${NC}"
echo -e "${RED}│  ALL associated infrastructure!             │${NC}"
echo -e "${RED}└─────────────────────────────────────────────┘${NC}"
echo ""
echo -e "${YELLOW}Before proceeding, ensure:${NC}"
echo "  1. The DC has been demoted (not the last DC in the domain)"
echo "  2. AD replication is healthy on remaining DCs"
echo "  3. DNS records for this DC have been cleaned up"
echo ""

read -r -p "Type 'yes' to confirm destruction: " confirm
[[ "$confirm" != "yes" ]] && echo "Aborted." && exit 0

cd terraform
terraform destroy \
  -var="windows_admin_password=${WIN_ADMIN_PASS:-placeholder}" \
  -auto-approve

echo "Infrastructure destroyed."

# GCP Windows Domain Controller — Terraform + Ansible

Automates provisioning and promotion of a Windows Server domain controller in Google Cloud (GCE), joining an **existing Active Directory domain**. Credentials are fetched securely from **Delinea Secret Server**.

---

## Architecture

```
                        ┌─────────────────────────────┐
                        │        GCP Project           │
                        │                              │
                        │  ┌──────────────────────┐   │
  Ansible Controller ───┼─►│  Windows Server 2022  │   │
  (WinRM :5985)         │  │  dc-02.example.com    │   │
                        │  │                       │   │
                        │  │  [AD-DS] [DNS] [RSAT] │   │
                        │  └──────────┬───────────┘   │
                        │             │ Replicates     │
                        └─────────────┼───────────────┘
                                      │
                        ┌─────────────▼───────────────┐
                        │    Existing AD Domain        │
                        │    (dc-01.example.com)       │
                        └─────────────────────────────┘
```

---

## Prerequisites

| Requirement | Details |
|---|---|
| Terraform | >= 1.6 |
| Ansible | >= 2.15 |
| Python | >= 3.10 |
| GCP Project | With Compute API enabled |
| GCP Auth | Service account or `gcloud auth application-default login` |
| VPC Connectivity | VPN or Interconnect to existing AD environment |
| Delinea Secret Server | Accessible from Ansible controller |
| Existing AD Domain | At least one reachable DC |

### Required Ansible Collections

```bash
ansible-galaxy collection install -r ansible/requirements.yml
```

### Required Python packages

```bash
pip install pywinrm requests-credssp google-auth
```

---

## Quick Start

### 1. Clone and configure

```bash
git clone https://github.com/your-org/gcp-ad-dc.git
cd gcp-ad-dc
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
cp ansible/group_vars/windows.yml.example ansible/group_vars/windows.yml
```

Edit both files with your environment values.

### 2. Set environment variables

```bash
export GOOGLE_PROJECT="my-gcp-project"
export GOOGLE_CREDENTIALS="/path/to/sa-key.json"   # or use ADC
export WIN_ADMIN_PASS="InitialLocalAdminP@ss!"      # temporary bootstrap password
export TSS_BASE_URL="https://secretserver.example.com"
export TSS_USERNAME="ansible-svc-account"
export TSS_PASSWORD="svc-account-password"
```

### 3. Run

```bash
chmod +x scripts/run.sh
./scripts/run.sh
```

Or step-by-step:

```bash
# Provision infrastructure
cd terraform
terraform init
terraform apply

# Run Ansible
cd ../ansible
ansible-playbook playbooks/promote_dc.yml
```

---

## Repository Layout

```
.
├── terraform/
│   ├── main.tf                  # GCE VM, disks, firewall rules
│   ├── variables.tf             # Input variable definitions
│   ├── outputs.tf               # Exported values (IP, name)
│   ├── terraform.tfvars.example # Example variable values
│   └── versions.tf              # Provider version constraints
│
├── ansible/
│   ├── ansible.cfg              # Ansible configuration
│   ├── requirements.yml         # Collection dependencies
│   ├── inventory/
│   │   └── gcp.yml              # Dynamic GCP inventory plugin
│   ├── group_vars/
│   │   └── windows.yml.example  # WinRM + credential config
│   ├── playbooks/
│   │   ├── promote_dc.yml       # Main DC promotion playbook
│   │   └── verify_dc.yml        # Post-promotion verification
│   └── roles/
│       ├── domain_controller/   # Install AD-DS, promote DC
│       └── post_dc_config/      # Sites, DNS, replication checks
│
├── scripts/
│   ├── run.sh                   # Full end-to-end orchestration
│   └── destroy.sh               # Tear down infrastructure
│
└── .github/
    └── workflows/
        └── deploy.yml           # GitHub Actions CI/CD pipeline
```

---

## Delinea Secret Server Integration

This repo uses the `delinea.core` Ansible collection to pull credentials at runtime. No secrets are stored in the repo.

| Secret ID | Purpose |
|---|---|
| `TSS_SECRET_ID_DOMAIN_ADMIN` | Domain admin account for DC promotion |
| `TSS_SECRET_ID_DSRM` | Directory Services Restore Mode password |
| `TSS_SECRET_ID_LOCAL_ADMIN` | Bootstrap local admin (WinRM auth) |

Set these as environment variables or in your CI/CD secrets store.

---

## Variables Reference

See [`terraform/variables.tf`](terraform/variables.tf) and [`ansible/group_vars/windows.yml.example`](ansible/group_vars/windows.yml.example) for full documentation of all configurable values.

---

## GitHub Actions

The included workflow (`.github/workflows/deploy.yml`) will:
1. Run `terraform plan` on every PR
2. Run `terraform apply` + Ansible on merge to `main`

Configure the following GitHub Actions secrets:

```
GCP_SA_KEY               # Base64-encoded service account JSON
WIN_ADMIN_PASS           # Bootstrap local admin password
TSS_BASE_URL             # Delinea Secret Server URL
TSS_USERNAME             # Delinea service account username
TSS_PASSWORD             # Delinea service account password
TSS_SECRET_ID_DOMAIN_ADMIN
TSS_SECRET_ID_DSRM
TSS_SECRET_ID_LOCAL_ADMIN
```

---

## Security Notes

- WinRM is configured with Basic auth **only during bootstrap**. After domain join, switch `ansible_winrm_transport` to `kerberos`.
- Firewall rules restrict WinRM/RDP to the Ansible controller IP range only.
- All secrets are fetched from Delinea at runtime — nothing is written to disk or logs (`no_log: true` is set on all credential tasks).
- The local Administrator password set during bootstrap should be rotated immediately after Ansible completes.

---

## License

MIT

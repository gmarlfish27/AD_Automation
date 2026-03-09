provider "google" {
  project = var.project_id
  region  = var.region
}

# ─────────────────────────────────────────────
# Static internal IP for DNS stability
# ─────────────────────────────────────────────
resource "google_compute_address" "dc_internal_ip" {
  name         = "${var.vm_name}-internal-ip"
  subnetwork   = var.subnet
  address_type = "INTERNAL"
  region       = var.region
  description  = "Static internal IP for domain controller ${var.vm_name}"
}

# ─────────────────────────────────────────────
# NTDS / SYSVOL data disk (separate from OS)
# ─────────────────────────────────────────────
resource "google_compute_disk" "ntds_disk" {
  name        = "${var.vm_name}-ntds"
  type        = "pd-ssd"
  zone        = var.zone
  size        = var.ntds_disk_size_gb
  description = "AD database, SYSVOL, and log files for ${var.vm_name}"
  labels      = var.labels
}

# ─────────────────────────────────────────────
# Firewall: WinRM + RDP from Ansible controller
# ─────────────────────────────────────────────
resource "google_compute_firewall" "allow_winrm_rdp" {
  name        = "${var.vm_name}-allow-mgmt"
  network     = var.network
  description = "Allow WinRM and RDP to domain controller from Ansible controller"
  priority    = 1000

  allow {
    protocol = "tcp"
    ports    = ["5985", "5986", "3389"]
  }

  source_ranges = [var.ansible_controller_cidr]
  target_tags   = ["domain-controller"]
}

# ─────────────────────────────────────────────
# Firewall: AD replication & client traffic
# ─────────────────────────────────────────────
resource "google_compute_firewall" "allow_ad_traffic" {
  name        = "${var.vm_name}-allow-ad"
  network     = var.network
  description = "Allow Active Directory replication and client authentication traffic"
  priority    = 1000

  allow {
    protocol = "tcp"
    ports = [
      "53",         # DNS
      "88",         # Kerberos
      "135",        # RPC Endpoint Mapper
      "389",        # LDAP
      "445",        # SMB (SYSVOL/NETLOGON)
      "464",        # Kerberos password change
      "636",        # LDAPS
      "3268",       # Global Catalog
      "3269",       # Global Catalog SSL
      "49152-65535" # RPC dynamic ports
    ]
  }

  allow {
    protocol = "udp"
    ports = [
      "53",  # DNS
      "88",  # Kerberos
      "123", # NTP
      "389", # LDAP
      "464"  # Kerberos password change
    ]
  }

  source_ranges = [var.ad_network_cidr]
  target_tags   = ["domain-controller"]
}

# ─────────────────────────────────────────────
# Firewall: ICMP for diagnostics
# ─────────────────────────────────────────────
resource "google_compute_firewall" "allow_icmp" {
  name        = "${var.vm_name}-allow-icmp"
  network     = var.network
  description = "Allow ICMP ping for diagnostics"
  priority    = 1000

  allow {
    protocol = "icmp"
  }

  source_ranges = [var.ad_network_cidr]
  target_tags   = ["domain-controller"]
}

# ─────────────────────────────────────────────
# Windows Server VM
# ─────────────────────────────────────────────
resource "google_compute_instance" "domain_controller" {
  name         = var.vm_name
  machine_type = var.machine_type
  zone         = var.zone
  description  = "Active Directory Domain Controller for ${var.domain_name}"
  labels       = var.labels

  tags = ["domain-controller"]

  boot_disk {
    initialize_params {
      image  = var.os_image
      size   = var.boot_disk_size_gb
      type   = "pd-ssd"
      labels = var.labels
    }
    auto_delete = false # Protect OS disk from accidental deletion
  }

  attached_disk {
    source      = google_compute_disk.ntds_disk.id
    device_name = "ntds"
    mode        = "READ_WRITE"
  }

  network_interface {
    network    = var.network
    subnetwork = var.subnet
    network_ip = google_compute_address.dc_internal_ip.address
    # No external IP — access via internal network only
  }

  metadata = {
    # Bootstrap WinRM so Ansible can connect immediately after boot
    windows-startup-script-ps1 = templatefile("${path.module}/scripts/bootstrap_winrm.ps1.tpl", {
      admin_password = var.windows_admin_password
    })

    sysprep-specialize-script-ps1 = <<-EOF
      Set-TimeZone -Id "UTC"
      Set-ItemProperty -Path "HKLM:\\SYSTEM\\CurrentControlSet\\Control\\TimeZoneInformation" -Name RealTimeIsUniversal -Value 1 -Type DWord
    EOF
  }

  service_account {
    # Minimal scopes — DC doesn't need GCP API access
    scopes = ["https://www.googleapis.com/auth/logging.write",
    "https://www.googleapis.com/auth/monitoring.write"]
  }

  scheduling {
    automatic_restart   = true
    on_host_maintenance = "MIGRATE"
    preemptible         = false
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  lifecycle {
    ignore_changes = [
      # Ignore metadata changes after initial bootstrap
      metadata["windows-startup-script-ps1"]
    ]
  }

  depends_on = [
    google_compute_disk.ntds_disk,
    google_compute_firewall.allow_winrm_rdp,
    google_compute_firewall.allow_ad_traffic
  ]
}

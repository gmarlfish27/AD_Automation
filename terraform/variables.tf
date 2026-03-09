variable "project_id" {
  description = "GCP Project ID"
  type        = string
}

variable "region" {
  description = "GCP region to deploy into"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "GCP zone to deploy into"
  type        = string
  default     = "us-central1-a"
}

variable "vm_name" {
  description = "Name of the domain controller VM instance"
  type        = string
  default     = "dc-02"
}

variable "machine_type" {
  description = "GCE machine type. n2-standard-4 recommended for DCs."
  type        = string
  default     = "n2-standard-4"
}

variable "os_image" {
  description = "Windows Server OS image"
  type        = string
  default     = "windows-cloud/windows-2022"
}

variable "boot_disk_size_gb" {
  description = "Size of the OS boot disk in GB"
  type        = number
  default     = 80
}

variable "ntds_disk_size_gb" {
  description = "Size of the NTDS/SYSVOL data disk in GB"
  type        = number
  default     = 40
}

variable "network" {
  description = "VPC network name or self-link"
  type        = string
}

variable "subnet" {
  description = "Subnet name or self-link"
  type        = string
}

variable "domain_name" {
  description = "Active Directory DNS domain name (e.g. example.com)"
  type        = string
}

variable "ansible_controller_cidr" {
  description = "CIDR range of Ansible controller(s) — used to restrict WinRM/RDP firewall rules"
  type        = string
  default     = "10.0.0.0/8"
}

variable "ad_network_cidr" {
  description = "CIDR range of the internal AD network — used for AD replication firewall rules"
  type        = string
  default     = "10.0.0.0/8"
}

variable "windows_admin_password" {
  description = "Bootstrap local Administrator password. Rotated by Delinea after provisioning."
  type        = string
  sensitive   = true
}

variable "labels" {
  description = "Labels to apply to all resources"
  type        = map(string)
  default = {
    managed-by  = "terraform"
    role        = "domain-controller"
    environment = "production"
  }
}

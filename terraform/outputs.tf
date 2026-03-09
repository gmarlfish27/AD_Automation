output "dc_internal_ip" {
  description = "Static internal IP address of the domain controller"
  value       = google_compute_address.dc_internal_ip.address
}

output "dc_instance_name" {
  description = "GCE instance name"
  value       = google_compute_instance.domain_controller.name
}

output "dc_instance_id" {
  description = "GCE instance ID"
  value       = google_compute_instance.domain_controller.instance_id
}

output "dc_zone" {
  description = "GCE zone the instance is deployed in"
  value       = google_compute_instance.domain_controller.zone
}

output "ntds_disk_name" {
  description = "Name of the NTDS data disk"
  value       = google_compute_disk.ntds_disk.name
}

output "ansible_inventory_hint" {
  description = "Quick hint for targeting this host with Ansible"
  value       = "ansible-playbook playbooks/promote_dc.yml -e ansible_host=${google_compute_address.dc_internal_ip.address}"
}

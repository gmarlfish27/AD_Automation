# bootstrap_winrm.ps1.tpl
# Rendered by Terraform templatefile() — sets local admin password and enables WinRM.
# This runs once on first boot via GCE windows-startup-script-ps1 metadata.

# ── Set local Administrator password ──────────────────────────────────────────
$adminPassword = ConvertTo-SecureString "${admin_password}" -AsPlainText -Force
$adminAccount  = Get-LocalUser -Name "Administrator"
$adminAccount | Set-LocalUser -Password $adminPassword
Enable-LocalUser -Name "Administrator"

# ── Configure WinRM ───────────────────────────────────────────────────────────
winrm quickconfig -force
winrm set winrm/config '@{MaxTimeoutms="1800000"}'
winrm set winrm/config/service '@{AllowUnencrypted="true"}'
winrm set winrm/config/service/auth '@{Basic="true"}'
winrm set winrm/config/winrs '@{MaxMemoryPerShellMB="1024"}'

# ── Open WinRM in Windows Firewall ────────────────────────────────────────────
netsh advfirewall firewall add rule `
  name    = "WinRM HTTP Ansible" `
  protocol= "TCP" `
  dir     = "in" `
  localport="5985" `
  action  = "allow"

# ── Ensure WinRM service starts automatically ─────────────────────────────────
Set-Service -Name WinRM -StartupType Automatic
Start-Service -Name WinRM

Write-Output "WinRM bootstrap complete."

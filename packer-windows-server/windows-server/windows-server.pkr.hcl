packer {
  required_plugins {
    vmware = {
      source  = "github.com/vmware/vmware"
      version = "~> 2.1"
    }
  }
}

variable "iso_url" {
  type        = string
  description = "Path or URL to use instead of the default Evaluation ISO. The build scripts set it to a copy that boots without \"Press any key\"."
  default     = ""
}

variable "iso_checksum" {
  type        = string
  description = "Optional SHA-256 checksum for replacement media, prefixed with sha256:."
  default     = ""

  validation {
    condition     = var.iso_checksum == "" || can(regex("^sha256:[0-9a-fA-F]{64}$", var.iso_checksum))
    error_message = "Supply the ISO checksum as sha256: followed by 64 hex digits."
  }
}

variable "default_iso_url" {
  type = string
}

variable "default_iso_checksum" {
  type = string
}

variable "administrator_password" {
  type      = string
  default   = "password"
  sensitive = true

  validation {
    condition     = var.administrator_password == "password" || (can(regex("^[ -~]{12,127}$", var.administrator_password)) && can(regex("[A-Z]", var.administrator_password)) && can(regex("[a-z]", var.administrator_password)) && can(regex("[0-9]", var.administrator_password)) && can(regex("[[:punct:]]", var.administrator_password)))
    error_message = "Use 12 to 127 printable ASCII characters including uppercase, lowercase, a digit, and punctuation."
  }
}

variable "keyboard_layout" {
  type        = string
  description = "Input locale for Windows Setup and the installed system, such as sv-SE or en-US."
  default     = "sv-SE"
}

variable "vmware_tools_iso" {
  type        = string
  description = "Optional path to the Windows VMware Tools ISO on the host. Defaults to the one installed with Workstation."
  default     = ""
}

locals {
  # Where Workstation installs the Windows VMware Tools ISO on Windows and Linux hosts.
  workstation_tools_iso = fileexists("C:/Program Files (x86)/VMware/VMware Workstation/windows.iso") ? "C:/Program Files (x86)/VMware/VMware Workstation/windows.iso" : "/usr/lib/vmware/isoimages/windows.iso"
}

variable "vm_name" {
  type = string
}

variable "guest_os_type" {
  type = string
}

variable "image_name" {
  type = string
}

source "vmware-iso" "windows-server" {
  iso_url              = coalesce(var.iso_url, var.default_iso_url)
  iso_checksum         = coalesce(var.iso_checksum, var.default_iso_checksum)
  vm_name              = var.vm_name
  output_directory     = var.vm_name
  guest_os_type        = var.guest_os_type
  version              = 21
  firmware             = "efi"
  cpus                 = 2
  memory               = 8192
  disk_size            = 102400
  disk_adapter_type    = "nvme"
  cdrom_adapter_type   = "sata"
  network              = "nat"
  network_adapter_type = "e1000e"
  # On Windows hosts "vmrun start ... gui" launches the Workstation GUI, which
  # inherits vmrun's output pipe, so Packer hangs at "Powering on virtual
  # machine". Start headless; open the VM in Workstation to watch the install.
  headless = true

  # Packer's key presses do not reach the "Press any key to boot from CD or DVD"
  # prompt under EFI. The build scripts (-NoPromptIso / --no-prompt-iso) pass a
  # copy of the ISO that boots without it, so no boot command is needed.

  cd_label = "PACKER"
  cd_content = {
    "Autounattend.xml" = templatefile("${path.root}/Autounattend.xml.pkrtpl", {
      allow_default_password = var.administrator_password == "password"
      image_name             = var.image_name
      keyboard_layout        = var.keyboard_layout
      password               = replace(replace(replace(var.administrator_password, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
    })
    "LabPasswordPolicy.inf" = replace(replace(file("${path.root}/LabPasswordPolicy.inf"), "\r\n", "\n"), "\n", "\r\n")
    "SetupComplete.cmd"     = replace(replace(file("${path.root}/SetupComplete.cmd"), "\r\n", "\n"), "\n", "\r\n")
    "specialize.ps1"        = replace(replace(file("${path.root}/specialize.ps1"), "\r\n", "\n"), "\n", "\r\n")
  }

  communicator   = "winrm"
  winrm_username = "Administrator"
  winrm_password = var.administrator_password
  winrm_use_ntlm = true
  winrm_timeout  = "2h"
  # Connect once to see that Setup has finished, then reconnect after any WinRM
  # service restarts at the end of Windows Setup have settled.
  pause_before_connecting = "1m"
  shutdown_command        = "shutdown.exe /s /t 15 /f /d p:4:1"

  # Attach the VMware Tools ISO as a CD; uploading 110 MB over WinRM takes far too long.
  tools_mode        = "attach"
  tools_source_path = coalesce(var.vmware_tools_iso, local.workstation_tools_iso)
  snapshot_name     = "Installed"
}

build {
  sources = ["source.vmware-iso.windows-server"]

  provisioner "powershell" {
    script = "${path.root}/install-vmware-tools.ps1"
  }

  provisioner "windows-restart" {
    restart_timeout = "20m"
  }

  provisioner "powershell" {
    script = "${path.root}/enable-iis.ps1"
  }
}

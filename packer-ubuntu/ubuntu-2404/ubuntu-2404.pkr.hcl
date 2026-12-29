packer {
  required_plugins {
    vmware = {
      version = "~> 2.1"
      source  = "github.com/vmware/vmware"
    }
  }
}

variable "cpus" {
  type    = string
  default = "2"
}

variable "disk_size" {
  type    = string
  default = "512000"
}

variable "headless" {
  type    = string
  default = "true"
}

variable "hostname" {
  type    = string
  default = "ubuntu"
}

variable "iso_checksum_ubuntu" {
  type    = string
  default = ""
}

variable "iso_urls_ubuntu" {
  type    = list(string)
  default = []
}

variable "memory" {
  type    = string
  default = "16392"
}

variable "ssh_password" {
  type    = string
  default = ""
}

variable "ssh_username" {
  type    = string
  default = ""
}

variable "vm_name" {
  type    = string
  default = "Ubuntu_24.04_64-bit"
}

variable "root_scripts" {
  type        = list(string)
  description = "Scripts to run as root after the base setup."
  default     = ["../scripts/gui.sh"]
}

variable "user_scripts" {
  type        = list(string)
  description = "Scripts to run as the build user after root_scripts."
  default     = ["../scripts/act-clean-ubuntu_2404.sh"]
}

source "vmware-iso" "ubuntu" {
  boot_wait = "5s"
  boot_command = [
    "c<wait>",
    "linux /casper/vmlinuz --- autoinstall ds=nocloud;",
    "<enter><wait>",
    "initrd /casper/initrd",
    "<enter><wait>",
    "boot",
    "<enter>"
  ]
  cd_content = {
    "meta-data" = ""
    "user-data" = templatefile("${path.root}/user-data.pkrtpl", { hostname = var.hostname })
  }
  cd_label             = "cidata"
  disk_size            = "${var.disk_size}"
  guest_os_type        = "ubuntu-64"
  headless             = "${var.headless}"
  iso_checksum         = "${var.iso_checksum_ubuntu}"
  iso_urls             = "${var.iso_urls_ubuntu}"
  output_directory     = "${var.vm_name}"
  shutdown_command     = "echo '${var.ssh_password}' | sudo -S shutdown -P now"
  ssh_password         = "${var.ssh_password}"
  ssh_port             = 22
  ssh_timeout          = "8000s"
  ssh_username         = "${var.ssh_username}"
  vm_name              = "${var.vm_name}"
  network_adapter_type = "vmxnet3"
  memory               = "${var.memory}"
  cpus                 = "${var.cpus}"
  usb                  = "true"
  snapshot_name        = "Installed"
  vmx_data = {
    "annotation" : "Packer version: ${packer.version}|0D|0AVM creation time: ${formatdate("DD MMM YYYY hh:mm ZZZ", timestamp())}|0D|0AUsername: ${var.ssh_username}|0D|0APassword: ${var.ssh_password}",
  }
}

build {
  sources = ["source.vmware-iso.ubuntu"]

  provisioner "shell" {
    environment_vars = ["SIFT_USER=${var.ssh_username}"]
    execute_command  = "echo '${var.ssh_password}' | {{ .Vars }} sudo -S -E bash '{{ .Path }}'"
    scripts = concat([
      "../scripts/setup.sh",
      "../scripts/disable_ipv6.sh"
    ], var.root_scripts)
  }

  provisioner "shell" {
    execute_command = "{{ .Vars }} bash '{{ .Path }}'"
    scripts = concat(var.user_scripts, [
      "../../scripts/user-setup.sh"
    ])
  }

  provisioner "shell" {
    execute_command = "echo '${var.ssh_password}' | {{ .Vars }} sudo -S -E bash '{{ .Path }}'"
    scripts = [
      "../scripts/cleanup.sh"
    ]
  }
}

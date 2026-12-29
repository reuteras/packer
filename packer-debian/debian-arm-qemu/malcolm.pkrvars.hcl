// Malcolm on Debian.
cpus         = "6"
disk_size    = 512000
memory       = "24576"
vm_name      = "Malcolm_Debian_64-bit"
user_scripts = ["../scripts/malcolm.sh"]

// Match the Debian ISO's automated install entry before the preseed loads.
installer_args = "auto=true priority=critical"

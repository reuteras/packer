// REMnux. It installs its own desktop, so gui.sh is not needed.
cpus         = "4"
disk_size    = "102400"
memory       = "8192"
hostname     = "remnux"
vm_name      = "REMnux_64-bit"
root_scripts = []
user_scripts = ["../scripts/remnux-tools-remnux.sh", "../scripts/fix-remnux.sh"]

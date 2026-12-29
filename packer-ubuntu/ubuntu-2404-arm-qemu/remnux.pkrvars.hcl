// REMnux. It installs its own desktop, so gui.sh is not needed.
cpus         = "4"
hostname     = "remnux"
vm_name      = "REMnux_arm64"
root_scripts = []
user_scripts = ["../scripts/remnux-tools-remnux.sh", "../scripts/fix-remnux.sh"]

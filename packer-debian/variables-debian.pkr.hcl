//  variables.pkr.hcl

// Defaults for all Debian installations
headless     = false
ssh_username = "user"
ssh_password = "password"

// Debian Trixie
iso_checksum_debian = "3770c7a54890f7574a68a8b402e553806a81d6bccfb379554caad3a9a857931e"
// A release is in debian-cd/current until the next one replaces it, and then
// moves to the archive. Packer tries the URLs in order.
iso_urls_debian = [
  "https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-13.8.0-amd64-netinst.iso",
  "https://cdimage.debian.org/mirror/cdimage/archive/13.8.0/amd64/iso-cd/debian-13.8.0-amd64-netinst.iso",
]

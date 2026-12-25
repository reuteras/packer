#!/bin/bash -eux

# Fail the build if anacron has the backdoor found in 2.3-46 to 2.3-53:
# https://github.com/reuteras/security-reports/blob/main/reports/2026/anacron-backdoor.md
status=$(dpkg-query -W -f='${db:Status-Status} ${Version}' anacron 2>/dev/null || true)
version=${status#installed }

if [[ "$status" != "installed "* ]]; then
    echo "anacron is not installed."
elif dpkg --compare-versions "$version" ge 2.3-46 &&
    dpkg --compare-versions "$version" lt 2.3-53.1; then
    echo "ERROR: anacron $version has a backdoor. Fixed in 2.3-53.1." >&2
    exit 1
else
    echo "anacron $version is not affected."
fi

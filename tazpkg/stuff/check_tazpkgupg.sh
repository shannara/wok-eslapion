#!/bin/sh
#
# /etc/init.d/check_tazpkgupg.sh : Check tazpkg upgrade script

. /etc/init.d/rc.functions

# We check if tazpkg need upgrade, if found lock install
# Block install package to avoid break system 
tazpkg up -r >/dev/null 2>&1
if grep -q tazpkg /var/lib/tazpkg/packages.up ; then
    touch /var/lock/tazpkgup.lock
fi

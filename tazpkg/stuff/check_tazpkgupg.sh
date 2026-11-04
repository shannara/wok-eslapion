#!/bin/sh
#
# /etc/init.d/check_tazpkgupg.sh : Check tazpkg upgrade script

. /etc/init.d/rc.functions

# We check if tazpkg need upgrade, if found lock install
# Block install package to avoid break system 
gw=$(route | grep default | awk -F' ' '{print $2}')

if [ -z "$gw" ]; then
    exit 0
fi

mirror=$(cat /var/lib/tazpkg/mirror | awk -F'/' '{print $3}')

if ping -c1 $gw -W 1 >/dev/null 2>&1; then
    if ping -c1 $mirror -W 1 >/dev/null 2>&1; then
        echo n | tazpkg up -r >/dev/null 2>&1
    fi
fi

if grep -q ^flags.*\ hypervisor /proc/cpuinfo && [ ! -f /var/lib/tazpkg/packages.list ] ; then
    # Check connectivity with wget, ping could be not work in virtual env
    if wget $mirror -T 1 --spider >/dev/null 2>&1 ; then
        echo n | tazpkg up -r >/dev/null 2>&1
    fi
fi

if [ -f /var/lib/tazpkg/packages.up ] ; then
    if grep -q tazpkg /var/lib/tazpkg/packages.up ; then
        touch /var/lock/tazpkgup.lock
    fi
fi

#!/system/bin/sh
sleep 5

RPROP=/data/adb/ap/bin/resetprop
if [ ! -x "$RPROP" ]; then RPROP="/data/adb/apd resetprop"; fi
$RPROP ro.boot.flash.locked 1 2>/dev/null
$RPROP ro.boot.verifiedbootstate green 2>/dev/null
$RPROP ro.secure 1 2>/dev/null
$RPROP ro.debuggable 0 2>/dev/null

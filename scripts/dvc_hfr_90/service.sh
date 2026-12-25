#!/system/bin/sh
MODDIR=${0%/*}
RT=/data/local/tmp/.dvc_hfr
mkdir -p "$RT"
for i in $(seq 1 30); do
  [ "$(getprop sys.boot_completed)" = "1" ] && break
  sleep 2
done
sleep 5
rm -f "$RT/stop"
settings put system peak_refresh_rate 90.0 2>/dev/null
settings put global peak_refresh_rate 90.0 2>/dev/null
pkill -f 'HfrCtl daemon' 2>/dev/null
sleep 1
(
  echo 'u:r:shell:s0' > /proc/self/attr/current 2>/dev/null
  exec setsid env CLASSPATH="$MODDIR/hfr.dex" "$MODDIR/hfr_ap" /system/bin HfrCtl daemon </dev/null >/dev/null 2>&1
) &
while true; do
  if [ ! -d "$MODDIR" ] || [ -f "$MODDIR/disable" ] || [ -f "$MODDIR/remove" ]; then
    touch "$RT/stop"
    exit 0
  fi
  sleep 5
done

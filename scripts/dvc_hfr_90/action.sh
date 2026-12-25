#!/system/bin/sh
MODDIR=${0%/*}
RT=/data/local/tmp/.dvc_hfr
mkdir -p "$RT"
rm -f "$RT/stop"
settings put system peak_refresh_rate 90.0
settings put global peak_refresh_rate 90.0
pkill -f 'HfrCtl daemon' 2>/dev/null
sleep 1
CLASSPATH="$MODDIR/hfr.dex" "$MODDIR/hfr_ap" /system/bin HfrCtl apply
(setsid env CLASSPATH="$MODDIR/hfr.dex" "$MODDIR/hfr_ap" /system/bin HfrCtl daemon </dev/null >/dev/null 2>&1) &
sleep 3
dumpsys display | grep mActiveModeId
dumpsys SurfaceFlinger | grep 'refresh-rate' | head -1

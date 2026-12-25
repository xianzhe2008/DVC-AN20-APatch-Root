#!/system/bin/sh
MODDIR=${0%/*}
RT=/data/local/tmp/.dvc_hfr
mkdir -p "$RT"
touch "$RT/stop"
CLASSPATH="$MODDIR/hfr.dex" $MODDIR/hfr_ap /system/bin HfrCtl restore >/dev/null 2>&1
sleep 2
pkill -f 'HfrCtl daemon' 2>/dev/null
rm -rf "$RT"
settings delete system peak_refresh_rate 2>/dev/null

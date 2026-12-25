MODDIR=${0%/*}
STATE_DIR=${RESCUE_STATE_DIR:-/data/adb/dvc_rescue_state}
MODS_DIR=${RESCUE_MODS_DIR:-/data/adb/modules}
DRY=${RESCUE_DRY_RUN:-0}
mkdir -p "$STATE_DIR"
if [ "$DRY" != "1" ]; then chmod 0700 "$STATE_DIR"; fi

now_str() { date '+%Y-%m-%d %H:%M:%S'; }

do_rescue() {
  reason="$1"
  touch_file="$STATE_DIR/last_rescue.txt"
  if [ "$DRY" = "1" ]; then
    echo "DRY_RUN_RESCUE: $reason" > "$touch_file"
  else
    echo "$(now_str) 触发救砖: $reason" > "$touch_file"
  fi
  echo "本次被禁用的模块:" >> "$touch_file"
  for d in "$MODS_DIR"/*; do
    [ -d "$d" ] || continue
    [ -f "$d/module.prop" ] || continue
    id=$(basename "$d")
    [ "$id" = "dvc_rescue_guard" ] && continue
    if [ -f "$STATE_DIR/whitelist" ] && grep -qx "$id" "$STATE_DIR/whitelist" 2>/dev/null; then
      echo "  - $id (白名单保护，跳过)" >> "$touch_file"
      continue
    fi
    touch "$d/disable"
    echo "  - $id" >> "$touch_file"
  done
  echo 0 > "$STATE_DIR/boot_count"
  if [ "$DRY" != "1" ]; then
    echo "$(now_str) 2秒后自动重启..." >> "$touch_file"
    sleep 2
    reboot
  fi
}

boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
echo "$(now_str) service.sh 启动 boot_id=$boot_id" >> "$STATE_DIR/history.log"
echo 1 > "$STATE_DIR/running.pid"

bc=$(cat "$STATE_DIR/boot_count" 2>/dev/null)
case "$bc" in ''|*[!0-9]*) bc=0 ;; esac
bc=$((bc + 1))
echo "$bc" > "$STATE_DIR/boot_count"
echo "$(now_str) 本次开机未完成计数 = $bc" >> "$STATE_DIR/history.log"

if [ "$bc" -ge 3 ]; then
  do_rescue "连续 ${bc} 次启动未能稳定进入系统"
  exit 0
fi

ok_time=0
elapsed=0
while [ "$elapsed" -lt 180 ]; do
  cur_boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
  if [ -n "$cur_boot_id" ] && [ -n "$boot_id" ] && [ "$cur_boot_id" != "$boot_id" ]; then
    exit 0
  fi
  if [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ]; then
    ok_time=$((ok_time + 5))
    if [ "$ok_time" -ge 20 ]; then
      echo 0 > "$STATE_DIR/boot_count"
      echo "$(now_str) 系统已稳定运行满20秒，计数清零，看门狗本次退出" >> "$STATE_DIR/history.log"
      rm -f "$STATE_DIR/running.pid"
      exit 0
    fi
  else
    ok_time=0
  fi
  sleep 5
  elapsed=$((elapsed + 5))
done

do_rescue "开机超过240秒仍无法稳定进入系统(卡Logo/第二屏/反复重启)"
exit 0

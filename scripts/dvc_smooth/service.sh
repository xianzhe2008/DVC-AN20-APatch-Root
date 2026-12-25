#!/system/bin/sh

for i in $(seq 1 30); do
  bc=$(getprop sys.boot_completed)
  if [ "$bc" = "1" ]; then
    break
  fi
  sleep 2
done
settings put global window_animation_scale 0.5
settings put global transition_animation_scale 0.5
settings put global animator_duration_scale 0.5

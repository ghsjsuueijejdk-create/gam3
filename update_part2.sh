#!/usr/bin/env bash
set -euo pipefail
for f in u06_overlay_p1.sh u07_overlay_p2.sh u08_overlay_p3.sh u10a_gamepad_input.sh u10b_overlay_focus.sh; do
  if [ -f "$f" ]; then bash "$f"; fi
done

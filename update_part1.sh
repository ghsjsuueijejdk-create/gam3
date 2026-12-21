#!/usr/bin/env bash
set -euo pipefail
for f in u01_configs.sh u02_models.sh u03_input.sh u04_main_p1.sh u04_main_p2.sh; do
  if [ -f "$f" ]; then bash "$f"; fi
done

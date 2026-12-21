#!/usr/bin/env bash
set -euo pipefail
for f in u06_overlay_p1.sh u07_overlay_p2.sh u08_overlay_p3.sh; do
  if [ -f "$f" ]; then bash "$f"; fi
done
mkdir -p app/src/main/res/values app/src/main/res/drawable app/src/main/res/mipmap-anydpi-v26
echo '<resources><string name="app_name">Gamepad Mapper Pro</string></resources>' > app/src/main/res/values/strings.xml
echo '<resources><style name="Theme.GamepadMapper" parent="Theme.AppCompat.NoActionBar"><item name="colorPrimary">#00E5FF</item><item name="android:windowBackground">#0D0F14</item></style></resources>' > app/src/main/res/values/themes.xml
echo '<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108"><path android:fillColor="#00E5FF" android:pathData="M0,0h108v108h-108z"/></vector>' > app/src/main/res/drawable/ic_app.xml
echo '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@drawable/ic_app"/><foreground android:drawable="@drawable/ic_app"/></adaptive-icon>' > app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml
cp app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml

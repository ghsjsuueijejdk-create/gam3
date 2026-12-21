#!/usr/bin/env bash
set -euo pipefail

mkdir -p app/src/main/res/drawable
mkdir -p app/src/main/res/mipmap-anydpi-v26
mkdir -p app/src/main/res/values

cat << 'EOF' > app/src/main/res/values/strings.xml
<resources>
    <string name="app_name">Gamepad Mapper Pro</string>
</resources>
EOF

cat << 'EOF' > app/src/main/res/values/themes.xml
<resources>
    <style name="Theme.GamepadMapper" parent="Theme.MaterialComponents.DayNight.NoActionBar">
        <item name="colorPrimary">#00E5FF</item>
        <item name="colorPrimaryVariant">#00B8D4</item>
        <item name="colorOnPrimary">#0D0F14</item>
        <item name="colorSecondary">#00E5FF</item>
        <item name="colorSecondaryVariant">#00B8D4</item>
        <item name="colorOnSecondary">#0D0F14</item>
        <item name="android:windowBackground">#0D0F14</item>
    </style>
</resources>
EOF

cat << 'EOF' > app/src/main/res/drawable/ic_launcher_background.xml
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient android:startX="0" android:startY="0" android:endX="108" android:endY="108" android:type="linear">
                <item android:offset="0.0" android:color="#FF1A2234" />
                <item android:offset="1.0" android:color="#FF090B10" />
            </gradient>
        </aapt:attr>
    </path>
    <path android:pathData="M54,54m-42,0a42,42 0,1 1,84 0a42,42 0,1 1,-84 0"
        android:strokeWidth="1.2" android:strokeColor="#5500E5FF" android:fillColor="#00000000" />
    <path android:pathData="M54,54m-35,0a35,35 0,1 1,70 0a35,35 0,1 1,-70 0"
        android:strokeWidth="0.8" android:strokeColor="#3300E5FF" android:fillColor="#00000000" />
</vector>
EOF

cat << 'EOF' > app/src/main/res/drawable/ic_launcher_foreground.xml
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:pathData="M36,43 C31,43 27.5,46.5 26.5,51.5 L24,65 C23,70.5 26.5,75 31.5,75 C35,75 38,72.5 40,69.5 L43,65 L65,65 L68,69.5 C70,72.5 73,75 76.5,75 C81.5,75 85,70.5 84,65 L81.5,51.5 C80.5,46.5 77,43 72,43 Z"
        android:fillColor="#00000000" android:strokeWidth="4.5" android:strokeColor="#3300E5FF" />
    <path android:pathData="M36,43 C31,43 27.5,46.5 26.5,51.5 L24,65 C23,70.5 26.5,75 31.5,75 C35,75 38,72.5 40,69.5 L43,65 L65,65 L68,69.5 C70,72.5 73,75 76.5,75 C81.5,75 85,70.5 84,65 L81.5,51.5 C80.5,46.5 77,43 72,43 Z"
        android:fillColor="#FF162033" android:strokeWidth="2.0" android:strokeColor="#FF00E5FF" />
    <path android:pathData="M33,53.5 h6 v1.6 h-2.2 v4 h-1.6 v-4 h-2.2 z" android:fillColor="#FF00E5FF" />
    <path android:pathData="M46,60m-4.2,0a4.2,4.2 0,1 1,8.4 0a4.2,4.2 0,1 1,-8.4 0"
        android:fillColor="#FF0D111A" android:strokeWidth="1.5" android:strokeColor="#FF00E5FF" />
    <path android:pathData="M46,60m-1.8,0a1.8,1.8 0,1 1,3.6 0a1.8,1.8 0,1 1,-3.6 0" android:fillColor="#FF00E5FF" />
    <path android:pathData="M62,60m-4.2,0a4.2,4.2 0,1 1,8.4 0a4.2,4.2 0,1 1,-8.4 0"
        android:fillColor="#FF0D111A" android:strokeWidth="1.5" android:strokeColor="#FF00E5FF" />
    <path android:pathData="M62,60m-1.8,0a1.8,1.8 0,1 1,3.6 0a1.8,1.8 0,1 1,-3.6 0" android:fillColor="#FF00E5FF" />
    <path android:pathData="M73,48.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0" android:fillColor="#FFFFD740" />
    <path android:pathData="M69,53.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0" android:fillColor="#FF448AFF" />
    <path android:pathData="M77,53.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0" android:fillColor="#FFFF5252" />
    <path android:pathData="M73,58.5m-2.4,0a2.4,2.4 0,1 1,4.8 0a2.4,2.4 0,1 1,-4.8 0" android:fillColor="#FF00E676" />
    <path android:pathData="M50,47.5 h3 v1.4 h-3 z" android:fillColor="#FF00E5FF" />
    <path android:pathData="M55,47.5 h3 v1.4 h-3 z" android:fillColor="#FF00E5FF" />
</vector>
EOF

cat << 'EOF' > app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF

cat << 'EOF' > app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
EOF

echo "✅ setup_02_resources.sh — ресурсы и иконки готовы."

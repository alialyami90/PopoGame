#!/bin/sh
# Builds both Android test apps into builds/ on Linux, without GitHub Actions. From any folder:
#   GODOT=/path/to/godot KEY=/path/to/test.keystore KEY_PASSWORD=... sh highway-chase/tools/build_android.sh
# Needs the Godot export templates, and: apt-get install apksigner zipalign adb openjdk-21-jdk-headless
# The key never goes in Git. Always use the same one, or phones refuse the new app until the old one is removed.
set -e
cd "$(dirname "$0")/.."; mkdir -p ../builds
S="$HOME/.config/godot/editor_settings-4.7.tres"; mkdir -p "$(dirname "$S")"
[ -f "$S" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$S"
sed -i "/^export\/android\/\(android\|java\)_sdk_path/d" "$S"; cat >> "$S" <<T
export/android/android_sdk_path = "${ANDROID_HOME:-/usr/lib/android-sdk}"
export/android/java_sdk_path = "${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")}"
T
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEY" GODOT_ANDROID_KEYSTORE_RELEASE_USER="${KEY_NAME:-chase}" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASSWORD"
"$GODOT" --path . --headless --import
"$GODOT" --path . --headless --export-release "Android test" ../builds/highway-chase.apk
"$GODOT" --path . --headless --export-release "Android test, everything unlocked" ../builds/highway-chase-unlocked.apk
for a in ../builds/highway-chase.apk ../builds/highway-chase-unlocked.apk; do apksigner verify "$a"; zipalign -c -P 16 4 "$a" 2>/dev/null || zipalign -c -p 4 "$a"; ls -l "$a"; done

#!/bin/sh
# Builds build/mother_tongue_of_hell.apk (debug-signed, for testing). Keeps its own Godot settings and
# signing key in .android_build so your editor settings are untouched. Keep that key: updates must be
# signed with the same one to install over an older version.
# First put Godot 4.8's android_debug.apk export template in .android_build/templates/.
set -e
cd "$(dirname "$0")/.."
B="$PWD/.android_build"
SDK="${ANDROID_HOME:-/opt/android-sdk}"
JDK="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}"
mkdir -p build "$B/config/godot" "$B/data"
# Godot 4.8 checks for build-tools 36.1.0 and platform 36. A non-Gradle build only uses apksigner, so
# offer the newest installed build-tools and an empty platform folder. (Gradle builds need the real ones.)
if [ ! -d "$SDK/build-tools/36.1.0" ] || [ ! -d "$SDK/platforms/android-36" ]; then
  mkdir -p "$B/sdk/build-tools" "$B/sdk/platforms/android-36"
  ln -sfn "$SDK/platform-tools" "$B/sdk/platform-tools"
  mkdir -p "$B/sdk/cmdline-tools"
  ln -sfn "$SDK/cmdline-tools/$(ls "$SDK/cmdline-tools" | sort -V | tail -1)" "$B/sdk/cmdline-tools/latest"
  ln -sfn "$SDK/build-tools/$(ls "$SDK/build-tools" | sort -V | tail -1)" "$B/sdk/build-tools/36.1.0"
  SDK="$B/sdk"
fi
touch build/.gdignore "$B/.gdignore"
[ -f "$B/debug.keystore" ] || "$JDK/bin/keytool" -genkeypair -keystore "$B/debug.keystore" -storepass android -keypass android \
  -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
cat > "$B/config/godot/editor_settings-4.8.tres" <<S
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JDK"
export/android/android_sdk_path = "$SDK"
export/android/debug_keystore = "$B/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
S
XDG_CONFIG_HOME="$B/config" XDG_DATA_HOME="$B/data" godot --headless --path . --export-debug Android build/mother_tongue_of_hell.apk

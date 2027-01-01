#!/usr/bin/env bash
# Restore binary assets (fonts, PNG icons, gradle wrapper jar) from base64 text files.
set -euo pipefail
cd "$(dirname "$0")/.."
find tool/assets_b64 -name "*.b64" -print0 | while IFS= read -r -d "" f; do
  dest="${f#tool/assets_b64/}"
  dest="${dest%.b64}"
  mkdir -p "$(dirname "$dest")"
  base64 -d "$f" > "$dest"
done
# Obsolete files that may still exist in the repo (snapshot pushes
# cannot delete): old PNG launcher icons would duplicate the new WebP
# icons and break the Android resource build, and the old hero mic PNG
# is replaced by WebP. Remove them after restoring.
rm -f android/app/src/main/res/mipmap-mdpi/ic_launcher.png \
      android/app/src/main/res/mipmap-hdpi/ic_launcher.png \
      android/app/src/main/res/mipmap-xhdpi/ic_launcher.png \
      android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png \
      android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png \
      assets/images/mic_datadate.png
echo "Binary assets restored."

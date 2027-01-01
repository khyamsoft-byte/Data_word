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

# --- Bundled TinyASR Persian model (Android APK only) ---------------------
# The model ships inside the APK so dictation works with no separate
# download (the HuggingFace download is unreliable from Iran). It is NOT
# committed to the repo and NOT a Flutter asset (that would bloat the web
# PWA); CI fetches it here, only for the Android build, into the Android
# assets folder. Files keep their gzip content but use a ".modelgz"
# extension: aapt silently decompresses ".gz" assets and strips the
# extension, which would break the SHA-256 check and extraction on device.
#
# Fetch runs when any of these is true:
#   * GITHUB_WORKFLOW contains "Android" (the Build Android APK workflow)
#   * FETCH_BUNDLED_MODEL=1 in the environment
#   * --with-model passed as an argument (local Android builds:
#     `bash tool/decode_assets.sh --with-model`)
# Local builds without network access to HuggingFace can instead point
# BUNDLED_MODEL_SOURCE_DIR at a folder containing fa.tzf.gz and
# silero_vad.onnx.gz; the files are copied from there and still verified.
fetch_model=0
case "${GITHUB_WORKFLOW:-}" in *Android*) fetch_model=1 ;; esac
if [ "${FETCH_BUNDLED_MODEL:-}" = "1" ]; then fetch_model=1; fi
for arg in "$@"; do
  if [ "$arg" = "--with-model" ]; then fetch_model=1; fi
done

if [ "$fetch_model" = "1" ]; then
  model_base="https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models"
  model_dir="android/app/src/main/assets/models"
  mkdir -p "$model_dir"

  sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
      sha256sum "$1" | awk '{print $1}'
    else
      shasum -a 256 "$1" | awk '{print $1}'
    fi
  }

  # $1 = source file name (fa.tzf.gz), $2 = bundled name, $3 = SHA-256
  fetch_one() {
    src_name="$1"
    dest="$model_dir/$2"
    expected="$3"
    if [ -f "$dest" ] && [ "$(sha256_of "$dest")" = "$expected" ]; then
      echo "Bundled model already present: $dest"
      return 0
    fi
    tmp="$dest.part"
    rm -f "$tmp"
    if [ -n "${BUNDLED_MODEL_SOURCE_DIR:-}" ] && [ -f "$BUNDLED_MODEL_SOURCE_DIR/$src_name" ]; then
      echo "Copying bundled model $src_name from $BUNDLED_MODEL_SOURCE_DIR"
      cp "$BUNDLED_MODEL_SOURCE_DIR/$src_name" "$tmp"
    else
      echo "Downloading bundled model $src_name from HuggingFace"
      curl -fL --retry 3 --retry-delay 5 -o "$tmp" "$model_base/$src_name"
    fi
    actual="$(sha256_of "$tmp")"
    if [ "$actual" != "$expected" ]; then
      echo "ERROR: SHA-256 mismatch for $src_name" >&2
      echo "  expected: $expected" >&2
      echo "  actual:   $actual" >&2
      rm -f "$tmp"
      exit 1
    fi
    mv "$tmp" "$dest"
    echo "Bundled model ready: $dest"
  }

  fetch_one "fa.tzf.gz" "fa.tzf.modelgz" \
    "88dce8f9af55e337f325834222808017fe5764a35e5a8ac52375b4779808e71f"
  fetch_one "silero_vad.onnx.gz" "silero_vad.onnx.modelgz" \
    "4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13"
fi

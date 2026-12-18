#!/bin/bash
# Run on the macOS build worker. Leave both IDs unset for Google test ads.
set -euo pipefail
app_id=${ADMOB_IOS_APP_ID:-}
unit_id=${ADMOB_IOS_REWARDED_ID:-}
config=ios/Flutter/AdMob.generated.xcconfig
if [[ -e "$config" ]]; then
  echo "Unexpected existing $config. Check for another build." >&2
  exit 1
fi
if [[ -z "$app_id" && -z "$unit_id" ]]; then
  echo "Using Google AdMob test ads."
  exec flutter build "$@"
fi

if [[ ! "$app_id" =~ ^ca-app-pub-[0-9]{16}~[0-9]{10}$ ||
      ! "$unit_id" =~ ^ca-app-pub-[0-9]{16}/[0-9]{10}$ ||
      "${app_id%~*}" != "${unit_id%/*}" ]]; then
  echo "Provide matching ADMOB_IOS_APP_ID and ADMOB_IOS_REWARDED_ID." >&2
  exit 1
fi

# Override the sample ID only for this build.
trap 'rm -f "$config"' EXIT
printf 'ADMOB_IOS_APP_ID = %s\n' "$app_id" > "$config"
flutter build "$@" --dart-define="ADMOB_IOS_REWARDED_ID=$unit_id"

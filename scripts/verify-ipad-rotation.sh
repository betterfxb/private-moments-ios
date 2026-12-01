#!/usr/bin/env bash
set -euo pipefail

preflight="$RUNNER_TEMP/RotationPreflight"
mkdir -p "$preflight"
if bash scripts/verify-mac.sh 2>&1 | tee "$preflight/first-attempt.log"; then
    exit 0
else
    status=$?
fi

if ! grep -Fxq 'PM_SIMULATOR_ROTATION_PREFLIGHT_DID_NOT_ROTATE' "$preflight/first-attempt.log" ||
   [[ ! -d "$PRIVATE_MOMENTS_RESULT_BUNDLE" ]]; then
    exit "$status"
fi

mv "$PRIVATE_MOMENTS_RESULT_BUNDLE" "$preflight/FirstAttempt.xcresult"
printf 'rotation_preflight_retry=1\n' >> "$GITHUB_OUTPUT"
printf '::warning::The first iPad simulator did not rotate its display during preflight. Its failure was preserved. Running once on a new simulator.\n'
simulator_id="$(xcrun simctl create 'Private Moments iPad rotation retry' "$PM_IPAD_DEVICE_TYPE" "$PM_IPAD_RUNTIME")"
xcrun simctl bootstatus "$simulator_id" -b
xcrun simctl ui "$simulator_id" appearance "$SIMULATOR_APPEARANCE"
xcrun simctl ui "$simulator_id" content_size "$SIMULATOR_TEXT_SIZE"
export IOS_SIMULATOR_DESTINATION="platform=iOS Simulator,id=$simulator_id"
printf 'IOS_SIMULATOR_DESTINATION=%s\n' "$IOS_SIMULATOR_DESTINATION" >> "$GITHUB_ENV"
exec bash scripts/verify-mac.sh

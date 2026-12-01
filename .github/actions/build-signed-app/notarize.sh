#!/usr/bin/env bash
# Submits one file (.zip or .dmg) to Apple's notary service and waits.
# Fails with the notary log when Apple does not accept it.
# Needs APPLE_ID, APPLE_PASSWORD and APPLE_TEAM_ID in the environment.
set -euo pipefail

file="$1"
result=$(xcrun notarytool submit "$file" \
  --apple-id "$APPLE_ID" --password "$APPLE_PASSWORD" --team-id "$APPLE_TEAM_ID" \
  --wait --output-format json)
echo "$result"
status=$(printf '%s' "$result" | jq -r .status)
if [ "$status" != "Accepted" ]; then
  id=$(printf '%s' "$result" | jq -r .id)
  xcrun notarytool log "$id" \
    --apple-id "$APPLE_ID" --password "$APPLE_PASSWORD" --team-id "$APPLE_TEAM_ID" || true
  echo "::error::notarization of $(basename "$file") ended with status '$status'"
  exit 1
fi

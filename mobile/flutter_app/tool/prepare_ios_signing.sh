#!/usr/bin/env bash
set -euo pipefail

for name in SANQI_IOS_CERTIFICATE_BASE64 SANQI_IOS_CERTIFICATE_PASSWORD SANQI_IOS_PROFILE_BASE64; do
  if [[ -z "${!name:-}" ]]; then
    echo "Missing signing secret: $name" >&2
    exit 1
  fi
done

umask 077
signing_dir="$RUNNER_TEMP/sanqi-ios"
mkdir -p "$signing_dir"
printf '%s' "$SANQI_IOS_CERTIFICATE_BASE64" | base64 -D > "$signing_dir/distribution.p12"
printf '%s' "$SANQI_IOS_PROFILE_BASE64" | base64 -D > "$signing_dir/profile.mobileprovision"
security cms -D -i "$signing_dir/profile.mobileprovision" > "$signing_dir/profile.plist"

python3 - "$signing_dir" "$SANQI_IOS_BUNDLE_ID" <<'PY'
import plistlib
import re
import sys
from pathlib import Path

directory = Path(sys.argv[1])
bundle_id = sys.argv[2]
with (directory / "profile.plist").open("rb") as file:
    profile = plistlib.load(file)

team = profile["TeamIdentifier"][0]
uuid = profile["UUID"]
entitlements = profile["Entitlements"]
if (
    not re.fullmatch(r"[A-Z0-9]{10}", team)
    or not re.fullmatch(r"[0-9A-Fa-f-]{36}", uuid)
    or entitlements.get("application-identifier") != f"{team}.{bundle_id}"
    or entitlements.get("get-task-allow") is not False
    or "ProvisionedDevices" in profile
    or profile.get("ProvisionsAllDevices", False)
):
    sys.exit(f"Expected an App Store distribution profile for {bundle_id}.")

(directory / "profile-uuid").write_text(uuid)
Path("ios/Flutter/SanqiReleaseSigning.xcconfig").write_text(
    f"DEVELOPMENT_TEAM[sdk=iphoneos*] = {team}\n"
    "CODE_SIGN_STYLE[sdk=iphoneos*] = Manual\n"
    "CODE_SIGN_IDENTITY[sdk=iphoneos*] = Apple Distribution\n"
    f"PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*] = {uuid}\n"
)
with (directory / "ExportOptions.plist").open("wb") as file:
    plistlib.dump(
        {
            "method": "app-store-connect",
            "signingStyle": "manual",
            "teamID": team,
            "signingCertificate": "Apple Distribution",
            "provisioningProfiles": {bundle_id: uuid},
        },
        file,
    )
PY

profile_dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profile_dir"
cp "$signing_dir/profile.mobileprovision" "$profile_dir/$(cat "$signing_dir/profile-uuid").mobileprovision"

keychain="$signing_dir/signing.keychain-db"
keychain_password=$(openssl rand -hex 32)
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security list-keychains -d user -s "$keychain"
security import "$signing_dir/distribution.p12" -k "$keychain" \
  -P "$SANQI_IOS_CERTIFICATE_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" > /dev/null
if ! security find-identity -v -p codesigning "$keychain" | grep -F 'Apple Distribution:' > /dev/null; then
  echo 'No valid Apple Distribution signing identity in the imported certificate.' >&2
  exit 1
fi
rm -f -- "$signing_dir/distribution.p12"

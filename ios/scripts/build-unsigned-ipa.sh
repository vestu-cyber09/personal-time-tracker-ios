#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd "$script_dir/../.." && pwd)"
repo_dir="$(cd "$repo_dir" && pwd)"
if [[ -n "${CM_BUILD_DIR:-}" ]]; then
  output_dir="$CM_BUILD_DIR/BuildArtifacts"
else
  echo "CM_BUILD_DIR is not set; run this script in a Codemagic build." >&2
  exit 1
fi
project_dir="$repo_dir/ios"

for tool in xcodebuild swiftc zip unzip; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'Required build tool not found: %s\n' "$tool" >&2
    exit 1
  fi
done

if ! command -v xcodegen >/dev/null 2>&1; then
  if ! command -v brew >/dev/null 2>&1; then
    echo "XcodeGen is missing and Homebrew is unavailable." >&2
    exit 1
  fi
  HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
fi

xcode_version="$(xcodebuild -version | awk 'NR == 1 { print $2 }')"
case "$xcode_version" in
  26.2*) ;;
  *)
    printf 'Expected Xcode 26.2.x; found %s\n' "$xcode_version" >&2
    exit 1
    ;;
esac

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/axiom-unsigned-ipa.XXXXXX")"
trap 'rm -rf "$temp_dir"' EXIT

cp "$project_dir/Tests/MorningRoutineResolverTests.swift" "$temp_dir/main.swift"
swiftc \
  "$project_dir/Shared/TimerSession.swift" \
  "$project_dir/App/ChartZoomState.swift" \
  "$temp_dir/main.swift" \
  -o "$temp_dir/morning-routine-tests"
"$temp_dir/morning-routine-tests"

xcodegen generate --spec "$project_dir/project.yml" --project "$project_dir"

xcodebuild \
  -project "$project_dir/PersonalTimeTracker.xcodeproj" \
  -scheme PersonalTimeTracker \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$temp_dir/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

app_dir="$temp_dir/DerivedData/Build/Products/Release-iphoneos/PersonalTimeTracker.app"
extension_dir="$app_dir/PlugIns/TimeTrackerLiveActivity.appex"
app_executable="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app_dir/Info.plist")"
extension_executable="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$extension_dir/Info.plist")"
app_bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app_dir/Info.plist")"
extension_bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$extension_dir/Info.plist")"

test -x "$app_dir/$app_executable"
test -x "$extension_dir/$extension_executable"
test "$app_bundle_id" = "com.skariyan2.PersonalTimeTracker"
test "$extension_bundle_id" = "com.skariyan2.PersonalTimeTracker.LiveActivity"

if [[ -e "$app_dir/embedded.mobileprovision" || -e "$extension_dir/embedded.mobileprovision" ]]; then
  echo "Unexpected provisioning profile found in an unsigned build." >&2
  exit 1
fi

package_dir="$temp_dir/package"
mkdir -p "$package_dir/Payload" "$output_dir"
cp -R "$app_dir" "$package_dir/Payload/"

ipa_path="$output_dir/PersonalTimeTracker-unsigned.ipa"
if [[ -e "$ipa_path" ]]; then
  printf 'Refusing to overwrite an existing artifact: %s\n' "$ipa_path" >&2
  exit 1
fi

temporary_ipa="$temp_dir/PersonalTimeTracker-unsigned.ipa"
(
  cd "$package_dir"
  zip -qry "$temporary_ipa" Payload
)
unzip -tq "$temporary_ipa"

ipa_entries="$(unzip -Z1 "$temporary_ipa")"
printf '%s\n' "$ipa_entries" | grep -Fqx "Payload/PersonalTimeTracker.app/$app_executable"
printf '%s\n' "$ipa_entries" | grep -Fqx "Payload/PersonalTimeTracker.app/PlugIns/TimeTrackerLiveActivity.appex/Info.plist"
printf '%s\n' "$ipa_entries" | grep -Fqx "Payload/PersonalTimeTracker.app/PlugIns/TimeTrackerLiveActivity.appex/$extension_executable"

mv "$temporary_ipa" "$ipa_path"
printf 'IPA_PATH=%s\n' "$ipa_path"
printf 'IPA_SIZE_BYTES=%s\n' "$(wc -c < "$ipa_path" | tr -d ' ')"
printf 'APP_BUNDLE_ID=%s\n' "$app_bundle_id"
printf 'EXTENSION_BUNDLE_ID=%s\n' "$extension_bundle_id"

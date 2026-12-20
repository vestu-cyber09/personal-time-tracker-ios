# iPhone deployment and Live Activity signing

Use this guide when shipping the iOS app to a physical iPhone. The app bundle
contains a Live Activity extension; signing that removes the extension breaks
the timer's Dynamic Island and Lock Screen activity even if the app itself
installs and runs.

## 1. Build and download from GitHub Actions

1. Commit and push the iOS changes to `main`. The `ios-build.yml` workflow runs
   the focused Swift checks and builds an unsigned device IPA.
2. Wait for the Actions run for that commit to complete successfully. Do not
   use an older artifact or an IPA from a failed run.
3. From the repository root, run:

   ```powershell
   .\get-ios-ipa.ps1
   ```

   The script downloads the artifact to
   `BuildArtifacts\ios-build-<commit>-run-<id>\PersonalTimeTracker-unsigned.ipa`.
   It requires `gh` to be installed and authenticated.
4. Confirm the IPA includes both of these entries before signing:

   ```text
   Payload/PersonalTimeTracker.app/PlugIns/TimeTrackerLiveActivity.appex/Info.plist
   Payload/PersonalTimeTracker.app/PlugIns/TimeTrackerLiveActivity.appex/TimeTrackerLiveActivity
   ```

   The GitHub workflow also checks the extension's app bundle and executable
   when packaging the IPA.

## 2. Install through SideStore

1. If SideStore is not installed yet, follow its
   [prerequisites](https://docs.sidestore.io/docs/installation/prerequisites)
   and [installation guide](https://docs.sidestore.io/docs/installation/install).
   The one-time SideStore setup uses a USB-connected computer and iLoader.
2. On the iPhone, connect to Wi-Fi and turn on LocalDevVPN. SideStore requires
   the VPN for installing, updating, and refreshing apps.
3. Make the IPA from the successful Actions run available in the iPhone Files
   app, then use SideStore's import/install flow to select it.
4. Sign in to SideStore with your Apple Account and let SideStore sign and
   install the IPA. Enter Apple credentials only in SideStore on your device.

The USB cable is for SideStore's initial setup; installing Truth's IPA is done
inside SideStore on the iPhone. Do not remove or strip
`TimeTrackerLiveActivity.appex`. The IPA is checked for the extension before
download. If SideStore reports an extension signing or provisioning error,
stop and keep the original IPA; do not retry with the extension removed.

## 3. Verify on the iPhone

1. If prompted, the user must trust the signing profile under
   **Settings → General → VPN & Device Management** and enable Developer Mode
   if iOS requests it.
2. Ensure **Settings → Apps → Truth → Live Activities** is enabled (wording or
   location can vary by iOS version).
3. Open Truth and start a short timer. Confirm its Live Activity appears on the
   Lock Screen or Dynamic Island. If the extension is missing, do not treat
   the deployment as verified.

Ask the user for explicit approval immediately before installing or reinstalling
on their device. Report the GitHub commit and Actions run used, the SideStore
installation result, and whether the on-device Live Activity was actually
tested.

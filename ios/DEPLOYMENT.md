# iPhone deployment and Live Activity signing

Use this guide when shipping the iOS app to a physical iPhone. The app bundle
contains a Live Activity extension; signing that removes the extension breaks
the timer's Dynamic Island and Lock Screen activity even if the app itself
installs and runs.

## Preferred free path: Appcircle Starter and SideStore

Appcircle Starter is advertised as always free, with one concurrent build, 20
builds per month, and a 30-minute maximum per build. Its account registration
and GitHub authorization are user actions. Do not enter payment details; if
registration requires a card, stop rather than continuing.

1. Create or sign in to an Appcircle account. When installing Appcircle's
   GitHub App, choose selective repository access and select only the private
   `lastt12-cyber/personal-time-tracker-ios` repository. Do not connect the
   public `vestu-cyber09/personal-time-tracker-ios` repository.
2. Create an iOS/Swift build profile for the private repository and the
   `appcircle-unsigned-ipa` branch. Select Xcode 26.2. If the configuration
   requests a project and scheme, enter
   `ios/PersonalTimeTracker.xcodeproj` and `PersonalTimeTracker`; the project
   is generated from `ios/project.yml` during the build.
3. Use a manual build trigger to avoid consuming free builds unintentionally.
   After Git Clone, add a Bash **Custom Script** step with:

   ```sh
   bash "$AC_REPOSITORY_DIR/ios/scripts/build-unsigned-ipa-appcircle.sh"
   ```

   This script runs the focused Swift checks, generates the Xcode project,
   builds the device app with code signing disabled, verifies the main app and
   Live Activity extension, then writes the IPA to Appcircle's
   `$AC_OUTPUT_DIR`. Do not add an Apple certificate or provisioning profile,
   and disable the default archive/export signing steps; this script creates
   the unsigned IPA itself.
4. After a successful run, use **Download Artifacts** to download
   `PersonalTimeTracker-unsigned.ipa`. The build script checks the archive and
   both expected bundle identifiers before making it an artifact.
5. Transfer the IPA to the iPhone, then import and install it using SideStore's
   IPA-install flow. SideStore signs the IPA on the iPhone with the Apple
   Account already configured there. The IPA is unsigned until then; the
   cloud build does not change certificates or install anything on the phone.
   Keep `TimeTrackerLiveActivity.appex` in the package.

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

## 2. Install through Sideloadly on Windows over USB

1. Install Sideloadly from its [official website](https://sideloadly.io/).
2. Connect the iPhone to the Windows PC with USB, unlock it, and approve the
   **Trust This Computer** prompt if it appears.
3. Open Sideloadly, select the connected iPhone, and load the IPA downloaded
   from the successful Actions run.
4. Sign and install using Sideloadly. Enter Apple Account credentials only in
   Sideloadly itself; never send them in chat or add them to this repository.
5. Keep the existing Axiom bundle ID to update the installed app. A separate
   test bundle ID allows the test and final app to coexist, but creates another
   Apple App ID. Using USB or a different installer does not bypass Apple's
   free-account App ID limit; free signing profiles also expire and need
   refreshing.

Do not remove or strip `TimeTrackerLiveActivity.appex`, change the bundle ID,
or enable Sideloadly's extension-removal option. The IPA is checked for the
extension before download. If signing or installation reports an extension
error, keep the original IPA and share the non-sensitive error text rather
than retrying with the extension removed.

## 3. Verify on the iPhone

1. If prompted, the user must trust the signing profile under
   **Settings → General → VPN & Device Management** and enable Developer Mode
   if iOS requests it.
2. Ensure **Settings → Apps → Axiom → Live Activities** is enabled (wording or
   location can vary by iOS version).
3. Open Axiom and start a short timer. Confirm its Live Activity appears on the
   Lock Screen or Dynamic Island. If the extension is missing, do not treat
   the deployment as verified.

Ask the user for explicit approval immediately before installing or reinstalling
on their device. Report the GitHub commit and Actions run used, the Sideloadly
installation result, and whether the on-device Live Activity was actually
tested.

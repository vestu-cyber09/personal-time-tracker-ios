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

## 2. Sign and install with iPASide

1. Connect the intended iPhone and confirm its name in iPASide before starting.
2. Choose the IPA for the successful commit and open **Advanced options**.
3. **Do not remove the extension.** Set **Remove all extensions** to off and
   verify **Keep TimeTrackerLiveActivity.appex** is on. The app card should
   indicate that the extension is kept, not removed.
4. Leave **Export unsigned IPA only** off when signing and installing directly
   with iPASide.
5. Start the sideload and wait for **Provision**, **Sign**, and **Install** to
   complete. Confirm the final status says **Installed**.

Important: iPASide can retain an enabled **Remove all extensions** option from
its advanced settings. A successful install is not proof the extension was
included. In the previous deployment, this option was on and iPASide reported
`1 extensions → removed`; the app then showed a timer error that the Live
Activity extension was missing. Turning that option off revealed
`Keep TimeTrackerLiveActivity.appex`, which was enabled before reinstalling.
Always check both extension controls for each deployment instead of assuming
the previous settings or the IPA filename guarantee the extension is kept.

If iPASide reports a signing/provisioning error for the kept extension, stop
and show the error to the user; do not retry by removing the extension. If
iPASide requests an Apple ID password or an operating-system authentication,
let the user enter it themselves.

## 3. Verify on the iPhone

1. If prompted, the user must trust the signing profile under
   **Settings → General → VPN & Device Management**.
2. Ensure **Settings → Apps → Truth → Live Activities** is enabled (wording or
   location can vary by iOS version).
3. Open Truth and start a short timer. Confirm its Live Activity appears on the
   Lock Screen or Dynamic Island. If the app says the extension is missing,
   do not treat the deployment as verified; recheck iPASide's extension
   settings and the installed build.

Ask the user for explicit approval immediately before signing/installing or
reinstalling on their device. Report the GitHub commit and Actions run used,
the signing/install result, and whether the on-device Live Activity was
actually tested. An iPASide `Installed` status alone does not verify the
Live Activity UI.

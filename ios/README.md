# Personal Time Tracker for iPhone

The iPhone app is the tracker interface. Google Apps Script remains its
authenticated API, and Google Sheets remains the data store. This project has
no browser-based tracker interface; the old Apps Script HTML page and its
web-page route have been removed. The separate VESTU website is unrelated.

## App features

- Run one timer at a time, with paused sessions resumable after tracking another activity
- See stopwatch hundredths in the Session screen and the Dynamic Island
- Show a date-driven countdown that continues into overtime in the Live Activity
- See the supplied Stopwatch and Timer SVG icons in the Home Screen widget and the Axiom app logo in compact and minimal Dynamic Island views
- Open the Session tab in Stopwatch or Timer mode from the small, Clock-inspired Home Screen widget
- Pinch to zoom and pan vertical time charts, with tap details and a reset-to-full-view control
- Open full-screen Daily time and Sleep charts with pinch-to-zoom; tap a Time
  chart day for its hourly breakdown and an activity to view its session details
- Preserve active timers locally and retry queued changes when syncing
- Continue a completed task in a new session while keeping its stopwatch and
  task-level session metrics cumulative
- Edit a completed session's interruption duration; total elapsed time stays
  fixed while actual work and related Sheet metrics are recalculated
- View time summaries, category distribution, daily totals, activity timeline,
  recent sessions, and date-range filters
- Swipe or multi-select completed sessions or timeline intervals for deletion,
  with a shared three-second Undo window across Session, Time, and Sleep
- Record sleep duration and quality, assign sleep to the wake-up date in
  Asia/Kolkata, and compare sleep with productive time
- Refresh data from the Google Sheet while the app is open

Timer and sleep changes are sent to Apps Script when the action is saved.
The app also syncs when it returns to the foreground and checks for changes
about every two minutes while open; pull to refresh and “Sync now” remain
available as manual options. While the app is open, it refreshes the active
session duration about once a minute. iOS does not keep the app running for
continuous background polling.
An Apps Script time-driven trigger can update the already-saved active session
in the Sheet about every 10 minutes while the app is closed; it cannot upload
changes that have not yet left the phone.

Session mutations and sheet maintenance update only rows whose stored values or
formulas need changing; they do not rewrite unchanged session rows. After the
first full sync, the app requests only changed sessions and deletions. Categories
and sleep records are refreshed with each sync. Google Sheets edits are detected
by the installed change triggers; if the change journal is missing or incomplete,
the app safely falls back to a full refresh.

Recently Deleted loads its sessions in pages and shows each batch as it arrives,
so the list can appear before all pages have finished loading.

Deletion requests are saved on the phone before the Undo window starts and are
retried when the app returns to the foreground or launches again. iOS may allow
a short background transfer after the app is closed, but a powered-off device
cannot contact Google Sheets until it is turned on and the app can run again.

When a timer is paused, choose **Track another activity** to start a separate
session. The paused session remains available to resume. Each work segment is
stored and displayed separately; tracked activity during the pause is excluded
from the original session's interruption time.

Continuing a completed task creates a new Session ID linked to the earlier
sessions by a Task ID. Session details show current-session metrics, cumulative
task metrics, and previous sessions newest first. Tapping the interruption card
for a completed session opens a duration picker capped at that session's total
elapsed time. Saving keeps that total fixed and recalculates actual work,
interruption, and estimate variance in the app and Sessions sheet. The Apps
Script adds the Task ID, estimate-count, initial-estimate, and interruption
override columns to the Sessions sheet and backfills existing rows on the next
sync. Changing an estimate while paused increments that session's count; its
first estimate is the baseline.
The paused estimate details show spent and remaining progress, plus the change
count and net estimate change when the original estimate is known. Older
changed sessions without a saved baseline can show the count but not a net
change. The Edit Estimate screen shows the cumulative task count.
Older rows without a task link are assigned their own Session ID as Task ID;
their earlier continuation relationships cannot be inferred reliably.

Sleep history, statistics, and date filters use the wake-up date in
Asia/Kolkata. The actual sleep start and wake-up timestamps and duration remain
unchanged.

The compact and minimal Dynamic Island views show the Axiom app logo. The
separate AlarmKit alarm presentation is controlled by iOS and uses its
system-provided icon; AlarmKit doesn't provide a custom app-logo slot there.
The system-rendered elapsed-time text continues to update independently.

The Live Activity uses a system-rendered date timer to count down to the
estimate deadline, then count up from it with a `+` prefix. This display
transition does not pause or otherwise change the session, so its work segment
continues uninterrupted while Axiom is in the background. The selected alarm
is scheduled independently for the estimate deadline. On iOS 26 and later,
AlarmKit presents the blue system "Estimate reached" alarm; supported sound
styles use a notification fallback on earlier versions.

## Build and signing limits

The GitHub Actions workflow runs focused logic tests and builds an unsigned
device IPA on pushes to `main`. Pull requests also build the iOS Simulator app;
manual runs can opt into that extra build. The Simulator build is validation
only and is not required to install the IPA on an iPhone. Superseded runs on
the same branch are cancelled. The workflow does not sign the app or access
Apple credentials. The unsigned IPA can be imported into SideStore, which signs
it on the iPhone. See [DEPLOYMENT.md](./DEPLOYMENT.md) for the Appcircle
Starter/SideStore path and the GitHub Actions fallback.
The workflow currently uses the `macos-26-intel` runner and selects Xcode 26.2
for AlarmKit. This CI build does not by itself certify compatibility with iOS
27.

The deployment minimum is iOS 16.2 because this starter uses Apple's
`ActivityContent` API. The bundle IDs in `project.yml` use `com.skariyan2` as a unique project prefix.
They can be changed before device signing if Apple reports an App ID conflict.
Interactive Live Activity controls require iOS 17 or later; earlier supported
iOS versions still show the timer without those controls. The signer must keep
the `TimeTrackerLiveActivity.appex` extension in the installed app; if it is
removed, neither Stopwatch nor Timer can appear on the Lock Screen or Dynamic
Island. Free Apple ID signing may impose limits on app extensions, so confirm
the extension remains installed before relying on Live Activities.

## Download the GitHub Actions IPA for a commit

Push iOS changes to `main` and GitHub Actions will build the unsigned device
IPA automatically. From the repository root, run:

```powershell
.\get-ios-ipa.ps1
```

The script waits for the Actions run for the current `main` commit, stops with
an error if that build fails or times out, and downloads the IPA into a unique
`BuildArtifacts\ios-build-<commit>-run-<id>` folder. It requires GitHub CLI
(`gh`) to be installed and authenticated once with `gh auth login`. Follow
[DEPLOYMENT.md](./DEPLOYMENT.md) to install through SideStore. The script uses
the configured `origin` remote; verify that it points to the intended private
repository before downloading. Keep
`TimeTrackerLiveActivity.appex` in the IPA for Lock Screen and Dynamic Island
timers.

## Build an unsigned IPA with Appcircle

Appcircle Starter can run this project's XcodeGen-based build as a custom
script. Connect only the private `lastt12-cyber/personal-time-tracker-ios`
repository. Set the iOS build profile to Xcode 26.2 and, if requested, enter
`ios/PersonalTimeTracker.xcodeproj` and the `PersonalTimeTracker` scheme
manually; XcodeGen creates that project during the build.

After Git Clone, add a Bash **Custom Script** step with:

```sh
bash "$AC_REPOSITORY_DIR/ios/scripts/build-unsigned-ipa-appcircle.sh"
```

The script runs the existing focused Swift checks, generates the Xcode project,
builds the device app with signing disabled, verifies both bundle IDs and the
Live Activity executable, and writes
`PersonalTimeTracker-unsigned.ipa` to Appcircle's `$AC_OUTPUT_DIR` for download.
It does not require an Apple certificate, provisioning profile, or paid Apple
Developer membership. Appcircle Starter currently lists one concurrent build,
20 builds per month, and a 30-minute maximum per build.

Before using Google sync, configure the iOS OAuth client ID, the OAuth web
client ID used to validate iPhone sign-in, and the Apps Script API URL in the
app configuration; configure the matching client IDs in `Sync.gs`. The OAuth
web client ID is for authentication, not a browser-based tracker website. Do
not publish a build with placeholder values.
Deploy the Apps Script project as the Google account that owns the spreadsheet.
After deploying the Apps Script project, run `authorizeTrackerOwnerEmailAccess`
once from the Apps Script editor as the owner and approve its requested scopes.
Run `installActiveSessionRefreshTrigger` once from the Apps Script editor to
enable the 10-minute active-session refresh, then approve Google's authorization
prompt. Run `installTrackerSyncChangeTriggers` once as well to enable automatic
incremental session updates from this device and Google Sheets edits. The first
sync after installation is a full refresh; later syncs transfer changed session
rows, with a full refresh used if change history is missing or incomplete. Keep
the hidden `Sync Changes` sheet intact.

## Generate the Xcode project on macOS

Install XcodeGen, then run:

```sh
brew install xcodegen
xcodegen generate --spec ios/project.yml --project ios
```

Open the generated project in Xcode for the physical-device signing and test
phase. Do not put an Apple ID password, signing certificate, or private key in
this repository or the simulator workflow.

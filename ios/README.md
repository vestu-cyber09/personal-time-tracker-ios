# Personal Time Tracker for iPhone

The iPhone app is the tracker interface. Google Apps Script remains its
authenticated API, and Google Sheets remains the data store. The separate
VESTU website is not part of this project.

## App features

- Run one timer at a time, with paused sessions resumable after tracking another activity
- See stopwatch hundredths in the Session screen and the Dynamic Island
- Hear or feel the estimate alert until it is stopped, without ending overtime tracking
- See the supplied Stopwatch and Timer SVG icons in the Home Screen widget and compact Dynamic Island
- Open the Session tab in Stopwatch or Timer mode from the small, Clock-inspired Home Screen widget
- Pinch to zoom and pan vertical time charts, with tap details and a reset-to-full-view control
- Open full-screen Daily time and Sleep charts with pinch-to-zoom; tap a Time
  chart day for its hourly breakdown and an activity to view its session details
- Preserve active timers locally and retry queued changes when syncing
- Continue a completed task in a new session while keeping its stopwatch and
  task-level session metrics cumulative
- View time summaries, category distribution, daily totals, activity timeline,
  recent sessions, and date-range filters
- Swipe or multi-select completed sessions or timeline intervals for deletion,
  with a shared three-second Undo window across Session, Time, and Sleep
- Record sleep duration and quality, assign sleep to the wake-up date in
  Asia/Kolkata, and compare sleep with productive time
- Refresh data from the Google Sheet while the app is open

Timer and sleep changes are sent to Apps Script when the action is saved.
The app also syncs when it returns to the foreground or when you pull to refresh.
While the app is open, it refreshes the active session duration about once a
minute. iOS does not keep the app running for continuous background polling.
An Apps Script time-driven trigger can update the already-saved active session
in the Sheet about every 10 minutes while the app is closed; it cannot upload
changes that have not yet left the phone.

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
task metrics, and previous sessions newest first. The Apps Script adds Task ID
and both estimate-count columns to the Sessions sheet, and backfills existing
rows on the next sync. Changing an estimate while paused increments that
session's count; its first estimate is the baseline and remains at zero. The
Edit Estimate screen shows the cumulative task count.
Older rows without a task link are assigned their own Session ID as Task ID;
their earlier continuation relationships cannot be inferred reliably.

Sleep history, statistics, and date filters use the wake-up date in
Asia/Kolkata. The actual sleep start and wake-up timestamps and duration remain
unchanged.

The Dynamic Island shows a fixed mode icon; its stopwatch hand and timer
progress ring do not animate. The system-rendered elapsed-time text continues
to update independently.

A timer or a stopwatch with an estimate requests notification permission and
schedules an alert for the estimate; the session keeps counting until stopped.
On iOS 26 and later, Truth uses AlarmKit for sound alarms after the system
authorization prompt. AlarmKit can alert through Silent Mode and Focus.
Other sound choices fall back to local notifications if AlarmKit is unavailable
or unauthorized; these follow iPhone notification, Silent Mode, and Focus
settings.
Choose vibration / buzz, a soft sound, a hard clock sound, or a sea sound in
the Estimate sheet; vibration / buzz is the default. While Truth is open, the
selected sound repeats or vibration taps continue until the alert is stopped.
In the background, vibration / buzz uses a bundled vibration-like sound through
AlarmKit only. If AlarmKit is unavailable or unauthorized, no notification
fallback is scheduled and vibration works only while Truth is open. Other
background alerts use AlarmKit when available or a local notification; local
notifications play their selected sound once. AlarmKit alarms continue until
stopped from the system alert.
Notification permissions and iPhone settings, including Focus and mute
settings, can suppress alerts or sounds, and the app cannot reliably detect
whether iOS actually played a scheduled sound. Use the X on the in-app alert
pill (or lower the volume while Truth is open) to stop a foreground alarm and
its alert presentation without stopping the session.

## Build and signing limits

The GitHub Actions workflow runs focused logic tests and builds an unsigned
device IPA on pushes to `main`. Pull requests also build the iOS Simulator app;
manual runs can opt into that extra build. The Simulator build is validation
only and is not required to install the IPA on an iPhone. Superseded runs on
the same branch are cancelled. The workflow does not sign the app or access
Apple credentials. iPASide can sign and install the unsigned IPA using your
Apple ID. See [DEPLOYMENT.md](./DEPLOYMENT.md) for the repeatable GitHub Actions
and iPASide procedure, including the required Live Activity extension checks.
The workflow currently uses the `macos-15` runner. A previous workflow in
this repository successfully used Xcode 16.4 and the iOS 18.5 SDK. It prints
the versions actually used. This CI build does not by itself certify
compatibility with iOS 27.

The deployment minimum is iOS 16.2 because this starter uses Apple's
`ActivityContent` API. The bundle IDs in `project.yml` use `com.skariyan2` as a unique project prefix.
They can be changed before device signing if Apple reports an App ID conflict.
Interactive Live Activity controls require iOS 17 or later; earlier supported
iOS versions still show the timer without those controls. The signer must keep
the `TimeTrackerLiveActivity.appex` extension in the installed app; if it is
removed, neither Stopwatch nor Timer can appear on the Lock Screen or Dynamic
Island. Free Apple ID signing may impose limits on app extensions, so confirm
the extension remains installed before relying on Live Activities.

## Download the latest IPA for a commit

Push iOS changes to `main` and GitHub Actions will build the unsigned device
IPA automatically. From the repository root, run:

```powershell
.\get-ios-ipa.ps1
```

The script waits for the Actions run for the current `main` commit, stops with
an error if that build fails or times out, and downloads the IPA into a unique
`BuildArtifacts\ios-build-<commit>-run-<id>` folder. It requires GitHub CLI
(`gh`) to be installed and authenticated once with `gh auth login`. Before
installing it, follow [DEPLOYMENT.md](./DEPLOYMENT.md) and make sure iPASide
keeps `TimeTrackerLiveActivity.appex`; otherwise the app installs without its
Lock Screen and Dynamic Island timer.

Before using Google sync, configure the iOS and web OAuth client IDs and the
Apps Script web app URL in the app configuration, and configure the matching
OAuth client IDs in `Sync.gs`. Do not publish a build with placeholder values.
After deploying the Apps Script project, run `authorizeTrackerOwnerEmailAccess`
once from the Apps Script editor as the owner and approve its requested scopes.
Run `installActiveSessionRefreshTrigger` once from the Apps Script editor to
enable the 10-minute active-session refresh, then approve Google's authorization
prompt.

## Generate the Xcode project on macOS

Install XcodeGen, then run:

```sh
brew install xcodegen
xcodegen generate --spec ios/project.yml --project ios
```

Open the generated project in Xcode for the physical-device signing and test
phase. Do not put an Apple ID password, signing certificate, or private key in
this repository or the simulator workflow.

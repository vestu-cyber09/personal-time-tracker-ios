# Personal Time Tracker for iPhone

The iPhone app is the tracker interface. Google Apps Script remains its
authenticated API, and Google Sheets remains the data store. The separate
VESTU website is not part of this project.

## App features

- Start, pause, resume, and stop one timer, including from the Live Activity
- See stopwatch hundredths in the Session screen and the Dynamic Island
- Hear the selected timer sound three times or feel five in-app vibration taps;
  silence the alarm without ending overtime tracking
- See a yellow stopwatch hand or countdown dial in the compact Dynamic Island
- Open the Session tab in Stopwatch or Timer mode from the small, Clock-inspired Home Screen widget
- Pinch to zoom and pan vertical time charts, with tap details and a reset-to-full-view control
- Tap a Daily time bar to open its hourly activity breakdown; tap an activity to view its session details
- Preserve active timers locally and retry queued changes when syncing
- View time summaries, category distribution, daily totals, activity timeline,
  recent sessions, and date-range filters
- Swipe or multi-select completed sessions for deletion, with a shared
  three-second Undo window across Session, Time, and Sleep
- Record sleep duration and quality, and compare sleep with productive time
- Refresh data from the Google Sheet while the app is open

Timer and sleep changes are sent to Apps Script when the action is saved.
The app also syncs when it returns to the foreground or when you pull to refresh.
While the app is open, it refreshes the active session duration about once a
minute. iOS does not keep the app running for continuous background polling.
An Apps Script time-driven trigger can update the already-saved active session
in the Sheet about every 10 minutes while the app is closed; it cannot upload
changes that have not yet left the phone.

The compact Dynamic Island stopwatch hand receives a one-second ActivityKit
update while Truth is open. iOS may coalesce these updates, and suspends the app
in the background, so the custom hand is not guaranteed to keep moving there.
The system-rendered elapsed-time text can continue updating independently.

A timer or a stopwatch with an estimate requests notification permission and
schedules an alert for the estimate; the session keeps counting until stopped.
On iOS 26 and later, Truth uses AlarmKit for sound alarms after the system
authorization prompt. AlarmKit can alert through Silent Mode and Focus.
If authorization is denied or AlarmKit is unavailable, Truth falls back to a
local notification, which follows iPhone notification, Silent Mode, and Focus
settings.
Choose vibration-only, a soft sound, a hard clock sound, or a sea sound in the
Estimate sheet; vibration-only is the default. While Truth is open, the selected
sound plays three times or vibration taps five times. If the estimate alarm
starts while Truth is open and the app then backgrounds, it schedules an
immediate notification handoff so iOS can continue alerting after foreground
audio is suspended.
Background notifications include visible text and the selected sound (three
repeats) when notification fallback is in use.
If the custom sound cannot be scheduled, it uses the iPhone's default
notification sound. A vibration-only alarm cannot produce the app's custom
haptics in the background, so it uses a visible text notification instead.
Notification permissions and iPhone settings, including Focus and mute
settings, can suppress alerts or sounds, and the app cannot reliably detect
whether iOS actually played a scheduled sound. Use the in-app Stop alert
control to silence a foreground alarm without stopping the session.

## Build and signing limits

The GitHub Actions workflow runs focused logic tests and builds an unsigned
device IPA on pushes to `main`. Pull requests also build the iOS Simulator app;
manual runs can opt into that extra build. The Simulator build is validation
only and is not required to install the IPA on an iPhone. Superseded runs on
the same branch are cancelled. The workflow does not sign the app or access
Apple credentials. iPASide can sign and install the unsigned IPA using your
Apple ID. The workflow uses the `macos-15-intel` runner, which a previous
workflow in this repository successfully used with Xcode 16.4 and the iOS
18.5 SDK. It prints the versions actually used. This CI build does not by
itself certify compatibility with iOS 27.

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
(`gh`) to be installed and authenticated once with `gh auth login`. After
reconnecting the iPhone, load the downloaded IPA in iPASide and complete
Apple's signing/install prompts there.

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

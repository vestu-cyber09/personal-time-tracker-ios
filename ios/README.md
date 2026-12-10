# Personal Timer for iPhone

This is the native SwiftUI timer and ActivityKit Live Activity starter. The timer
stores its start time locally, so its elapsed time is calculated from the saved
timestamp rather than an interval that must keep running.

## What this phase includes

- One active timer at a time
- Activity description and category
- Local persistence for active and completed sessions
- Lock Screen and Dynamic Island Live Activity layouts
- An unsigned iOS Simulator build on GitHub Actions

## Build and signing limits

The GitHub Actions workflow builds for the iOS Simulator only and does not sign
the app or access Apple credentials. Its artifact cannot be installed on an
iPhone. The workflow uses the `macos-15-intel` runner, which a previous
workflow in this repository successfully used with Xcode 16.4 and the iOS 18.5
SDK. It prints the versions actually used. This CI build does not by itself
certify compatibility with iOS 27.

The deployment minimum is iOS 16.2 because this starter uses Apple's
`ActivityContent` API. The bundle IDs in `project.yml` use `com.example` as
placeholders. They must be changed to unique IDs before device signing. A
temporary Mac with Xcode 27 will be used for the iOS 27 device build and signing
checks. Free Apple ID signing may impose limits on app extensions; that
compatibility must be tested before relying on the Live Activity on the phone.

## Generate the Xcode project on macOS

Install XcodeGen, then run:

```sh
brew install xcodegen
xcodegen generate --spec ios/project.yml --project ios
```

Open the generated project in Xcode for the physical-device signing and test
phase. Do not put an Apple ID password, signing certificate, or private key in
this repository or the simulator workflow.

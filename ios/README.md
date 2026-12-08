# iPhone timer companion

This is a separate, iPhone-only timer. It keeps one active session on the phone and shows its elapsed time in a Live Activity. On iPhones with Dynamic Island, the timer appears there; on other supported iPhones, it appears on the Lock Screen.

This companion does not connect to Google Sheets and does not keep completed-session history. The existing web tracker remains unchanged.

## Requirements

- iOS 16.1 or later.
- Live Activities enabled in iPhone Settings.
- An iPhone model with Dynamic Island to see the timer there.

## Build

The GitHub Actions workflow builds an unsigned iOS Simulator app to verify the source. It does not create an iPhone-installable app. Installing on a physical iPhone requires Apple code signing and provisioning.

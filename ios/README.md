# iPhone timer companion

This is a separate, iPhone-only timer. It keeps one active session on the phone and shows its elapsed time in a Live Activity. On iPhones with Dynamic Island, the timer appears there; on other supported iPhones, it appears on the Lock Screen.

This companion does not connect to Google Sheets and does not keep completed-session history. The existing web tracker remains unchanged.

## Requirements

- iOS 16.1 or later.
- Live Activities enabled in iPhone Settings.
- An iPhone model with Dynamic Island to see the timer there.

## Build

The GitHub Actions workflow builds the app for the iOS Simulator and creates an unsigned iPhone `.ipa` artifact for personal sideloading. The `.ipa` is not signed for direct installation; AltStore Classic must sign it with your Apple ID.

With a free Apple ID, sideloaded apps expire after 7 days and must be refreshed. See the [AltStore Windows installation guide](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows.md). Enter your Apple ID only in AltServer, never in this repository or GitHub.

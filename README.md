# chess_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Server settings for phone sign-in

Phone sign-in sends a fresh 6-digit code each time. Set these on the server:

- `OTP_WEBHOOK_URL`: an SMS gateway endpoint. The server POSTs `{ phoneNumber, code, message }` to it. Without it, phone sign-in is turned off and players can still play as guests.
- `OTP_WEBHOOK_TOKEN` (optional): sent to the gateway as a Bearer token.
- `OTP_DEV_MODE=1`: local testing only. The code comes back in the response instead of by SMS. It is ignored when `NODE_ENV=production`.

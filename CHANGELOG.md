# Changelog

## [0.2.0] — 2026-12-04

- Phone navigation row: `DeviceStream` now shows a dark Back / Home / Recent row directly under the video, matching Mobilerun Cloud and the React and Compose SDKs. The video is fitted to the device's aspect ratio, and the row sits at the video's width in portrait and landscape. Custom navigation rows get their own measured height; `showsNavigation` still turns the row off.
- The navigation keys are enabled only while the stream is connected, control is allowed and the control channel is open, and they shrink to fit narrow widths.
- Stopped devices: new `DeviceStream` parameters `deviceState`, `showsResumeButton` (default `true`) and `onResume`. With `deviceState: "stopped"` the view shows a "Device stopped" pill and a Play button that runs `onResume`, shows "Starting" while it runs and offers Play again if the device is still stopped. The session stays owned by your app; see the default UI guide for restarting the stream once the device leaves `stopped`.
- `StreamLabels` gains `resume`, `stopped` and `starting`.
- Upgrade note: the `DeviceStream` initializers and the long `StreamLabels` initializer gain defaulted parameters. Existing source compiles unchanged, but code built against 0.1.0 must be rebuilt. The default navigation bar uses the new dark look.
- README: the install step now comes first.

## [0.1.0] — 2026-11-24

- Microphone and camera publish: startPublish / stopPublish with publish state and reasons, and a built-in control over the stream when the device supports it.
- Agent skill skills/mobilerun-device-stream for integrating the SDK.
- Connection errors: `DeviceStreamSession.onError` / `lastError` with reasons `credentials_unavailable`, `connection_refused`, `token_rejected` (upgrade 401), `disconnected`, `device_unavailable` and `unknown`, and a `final` flag.
- `StreamCredentials.tokenProvider` is recommended: a fresh key before every connect attempt. The static token is legacy and deprecated (reconnects reuse it; one log warning per session).
- `StreamLabels.disconnected` for reconnecting after a dropped session.
- Live iOS device streaming with automatic reconnect and audio controls.
- SwiftUI and UIKit video with touch, pointer, keyboard and system-key input.
- Default stream controls, customizable labels, themes and Liquid Glass chrome.
- Backend-driven task approvals with polling and custom actions.
- Read-only stream statistics and connection timing.
- Visibility and wake lifecycle integration.
- Screenshots with cancellation and timeout handling.

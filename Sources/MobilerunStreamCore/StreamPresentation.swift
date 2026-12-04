// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

/// Shared default chrome/input mapping. Backend authorization remains authoritative.
package struct StreamPresentation {
    package let canControl: Bool
    package let showsPlaceholder: Bool
    package let showsUnavailable: Bool
    /// The device is stopped: the stopped view replaces video and overlays, and input is off.
    package let showsStopped: Bool
    package let showsNavigation: Bool
    /// The stream is live: the video is fitted into a phone box with the navigation row under it.
    package let isStreaming: Bool
    /// Navigation keys need live control and an open control data channel.
    package let navigationEnabled: Bool
    package init(status: StreamStatus, hasControl: Bool, isClosed: Bool = false,
                 deviceState: String? = nil, showsNavigation: Bool = true, controlOpen: Bool = true) {
        let stopped = deviceState == "stopped"
        showsStopped = stopped
        self.showsNavigation = showsNavigation && !stopped
        canControl = hasControl && !isClosed && status != .unavailable && !stopped
        isStreaming = status == .connected && !stopped
        navigationEnabled = canControl && status == .connected && controlOpen
        showsUnavailable = status == .unavailable && !stopped
        switch status {
        case .connecting, .reconnecting: showsPlaceholder = !stopped
        default: showsPlaceholder = false
        }
    }
}

/// Play button visibility on the stopped view.
package struct StoppedPresentation {
    package let showsResume: Bool
    package init(showsResumeButton: Bool, hasResumeAction: Bool, resuming: Bool) {
        showsResume = showsResumeButton && hasResumeAction && !resuming
    }
}

/// "Starting" state of the stopped view: set by a tap, cleared when `onResume` settles, on a
/// failure, or on a device state change. A settle of an earlier attempt is ignored.
package struct ResumeProgress: Equatable {
    package private(set) var resuming = false
    private var attempt = 0
    package init() {}
    /// Identifies one resume attempt; the next begin invalidates it.
    package struct Ticket: Equatable { fileprivate let attempt: Int }
    /// Returns nil while a resume is already running, so the caller ignores the tap.
    package mutating func begin() -> Ticket? {
        if resuming { return nil }
        resuming = true
        attempt += 1
        return Ticket(attempt: attempt)
    }
    /// `onResume` returned or threw (including cancellation): the attempt is over.
    package mutating func settle(_ ticket: Ticket) {
        guard ticket == Ticket(attempt: attempt) else { return }
        resuming = false
    }
    /// The device state or the target changed: Starting ends. Earlier tickets stay stale because the
    /// next `begin` issues a new one.
    package mutating func reset() { resuming = false }
}

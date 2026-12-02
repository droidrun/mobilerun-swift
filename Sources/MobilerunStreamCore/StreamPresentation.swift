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
    package init(status: StreamStatus, hasControl: Bool, isClosed: Bool = false,
                 deviceState: String? = nil, showsNavigation: Bool = true) {
        let stopped = deviceState == "stopped"
        showsStopped = stopped
        self.showsNavigation = showsNavigation && !stopped
        canControl = hasControl && !isClosed && status != .unavailable && !stopped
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

/// "Starting" state of the stopped view: set by a tap, cleared by a failure or a device state change.
package struct ResumeProgress: Equatable {
    package private(set) var resuming = false
    package init() {}
    /// Returns false while a resume is already running, so the caller ignores the tap.
    package mutating func begin() -> Bool {
        if resuming { return false }
        resuming = true
        return true
    }
    /// Any thrown error, including cancellation, ends the attempt.
    package mutating func fail() { resuming = false }
    package mutating func deviceStateChanged() { resuming = false }
}

// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

import Testing
@testable import MobilerunStreamCore

@Suite struct StreamPresentationTests {
    @Test func defaultShowsNavigation() {
        let presentation = StreamPresentation(status: .connected, hasControl: true)
        #expect(presentation.showsNavigation)
        #expect(!presentation.showsStopped)
    }
    @Test func navigationFlagOffHidesNavigation() {
        let presentation = StreamPresentation(status: .connected, hasControl: true, showsNavigation: false)
        #expect(!presentation.showsNavigation)
    }
    @Test func stoppedReplacesVideoOverlaysAndInput() {
        for status in [StreamStatus.connecting, .reconnecting(attempt: 2), .unavailable, .connected] {
            let presentation = StreamPresentation(status: status, hasControl: true, deviceState: "stopped")
            #expect(presentation.showsStopped)
            #expect(!presentation.showsNavigation)
            #expect(!presentation.canControl)
            #expect(!presentation.showsPlaceholder)
            #expect(!presentation.showsUnavailable)
        }
    }
    @Test func otherStatesKeepTodaysBehaviour() {
        let presentation = StreamPresentation(status: .connecting, hasControl: true, deviceState: "ready")
        #expect(!presentation.showsStopped)
        #expect(presentation.showsPlaceholder)
        #expect(presentation.canControl)
        #expect(presentation.showsNavigation)
    }
    @Test(arguments: [
        (true, true, false, true),
        (false, true, false, false),
        (true, false, false, false),
        (true, true, true, false),
    ])
    func playShowsOnlyWithFlagCallbackAndNotResuming(
        flag: Bool, callback: Bool, resuming: Bool, expected: Bool
    ) {
        let play = StoppedPresentation(showsResumeButton: flag, hasResumeAction: callback,
                                       resuming: resuming)
        #expect(play.showsResume == expected)
    }
    @Test func resumeProgressFollowsTapFailureAndStateChange() {
        var progress = ResumeProgress()
        #expect(!progress.resuming)
        let first = progress.begin()
        #expect(first)
        #expect(progress.resuming)
        let second = progress.begin()
        #expect(!second)
        progress.fail()
        #expect(!progress.resuming)
        let third = progress.begin()
        #expect(third)
        progress.deviceStateChanged()
        #expect(!progress.resuming)
    }
}

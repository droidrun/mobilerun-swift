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
    @Test func resumeProgressFollowsTapSettleAndStateChange() {
        var progress = ResumeProgress()
        #expect(!progress.resuming)
        let first = progress.begin()
        #expect(first != nil)
        #expect(progress.resuming)
        #expect(progress.begin() == nil)
        progress.settle(first!)
        #expect(!progress.resuming)
        let second = progress.begin()
        #expect(second != nil)
        progress.reset()
        #expect(!progress.resuming)
    }
    @Test func settleOfAnEarlierTargetIsIgnored() {
        var progress = ResumeProgress()
        let old = progress.begin()!
        progress.reset()
        #expect(!progress.resuming)
        let current = progress.begin()!
        progress.settle(old)
        #expect(progress.resuming)
        progress.settle(current)
        #expect(!progress.resuming)
    }
    @Test func staleSettleAfterStateChangeDoesNotEndANewerAttempt() {
        var progress = ResumeProgress()
        let first = progress.begin()!
        progress.reset()
        let second = progress.begin()!
        progress.settle(first)
        #expect(progress.resuming)
        progress.settle(second)
        #expect(!progress.resuming)
    }
    @Test(arguments: [
        (StreamStatus.connected, true, true, true),
        (.connected, true, false, false),
        (.connected, false, true, false),
        (.connecting, true, true, false),
        (.reconnecting(attempt: 1), true, true, false),
        (.unavailable, true, true, false),
    ])
    func navigationNeedsLiveControlAndAnOpenChannel(
        status: StreamStatus, hasControl: Bool, open: Bool, expected: Bool
    ) {
        let presentation = StreamPresentation(status: status, hasControl: hasControl, controlOpen: open)
        #expect(presentation.navigationEnabled == expected)
    }
    @Test func streamingMeansConnectedAndNotStopped() {
        #expect(StreamPresentation(status: .connected, hasControl: true).isStreaming)
        #expect(!StreamPresentation(status: .connected, hasControl: true, deviceState: "stopped").isStreaming)
        #expect(!StreamPresentation(status: .connecting, hasControl: true).isStreaming)
    }
}

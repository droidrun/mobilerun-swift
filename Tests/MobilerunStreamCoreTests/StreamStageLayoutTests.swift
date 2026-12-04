// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

import CoreGraphics
import Testing
@testable import MobilerunStreamCore

@Suite struct StreamStageLayoutTests {
    private func layout(_ container: CGSize, nav: CGFloat = 36, _ size: VideoSize? = nil)
        -> StreamStageLayout {
        StreamStageLayout(container: container, navigationHeight: nav, size: size)
    }

    @Test func wideFrameIsWidthLimitedAndRowSitsUnderIt() {
        let stage = layout(CGSize(width: 1000, height: 800), nav: 36, VideoSize(width: 1920, height: 1080))
        #expect(abs(stage.video.width - 1000) <= 1)
        #expect(abs(stage.video.height - 562.5) <= 1)
        #expect(stage.navigation.minY == stage.video.maxY)
        #expect(stage.navigation.width == stage.video.width)
        #expect(abs(stage.video.minY - (800 - 562.5 - 36) / 2) <= 1)
    }
    @Test func portraitFrameInAWideContainerIsHeightLimited() {
        let stage = layout(CGSize(width: 1000, height: 800), nav: 36, VideoSize(width: 360, height: 800))
        #expect(abs(stage.video.height - 764) <= 1)
        #expect(abs(stage.video.width / stage.video.height - 0.45) < 0.001)
        #expect(stage.navigation.width == stage.video.width)
        #expect(stage.navigation.maxY <= 800 + 0.001)
    }
    @Test func tallerNavigationSlotShrinksTheVideo() {
        let small = layout(CGSize(width: 1000, height: 800), nav: 36, VideoSize(width: 360, height: 800))
        let tall = layout(CGSize(width: 1000, height: 800), nav: 100, VideoSize(width: 360, height: 800))
        #expect(abs(tall.video.height - 700) <= 1)
        #expect(tall.video.height < small.video.height)
        #expect(tall.navigation.height == 100)
    }
    @Test func emptySlotReservesNothing() {
        let stage = layout(CGSize(width: 1000, height: 800), nav: 0, VideoSize(width: 360, height: 800))
        #expect(abs(stage.video.height - 800) <= 1)
        #expect(stage.navigation.height == 0)
    }
    @Test func unknownSizeUsesTheDefaultRatioAndAStreamChangeFallsBack() {
        let known = layout(CGSize(width: 1000, height: 836), nav: 36, VideoSize(width: 1080, height: 1920))
        #expect(abs(known.video.width / known.video.height - 0.5625) < 0.001)
        let changed = layout(CGSize(width: 1000, height: 836), nav: 36, nil)
        #expect(abs(changed.video.width / changed.video.height - 9.0 / 20.0) < 0.001)
    }
}

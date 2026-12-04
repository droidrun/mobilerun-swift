// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

import CoreGraphics

/// Phone box of the streaming state: the fitted video with the navigation row directly under it.
package struct StreamStageLayout: Equatable {
    /// Ratio used until the first frame size is known and after a stream change.
    package static let defaultVideo = VideoSize(width: 9, height: 20)
    package let video: CGRect
    package let navigation: CGRect

    /// Fits the frame into `container` minus the navigation height with the renderer's aspect-fit rule.
    package init(container: CGSize, navigationHeight: CGFloat, size: VideoSize?) {
        let nav = max(0, navigationHeight)
        let bounds = CGRect(x: 0, y: 0, width: container.width, height: container.height - nav)
        let fitted = InputGeometry(bounds: bounds, video: size ?? Self.defaultVideo)?.rect ?? .zero
        let top = (container.height - fitted.height - nav) / 2
        video = CGRect(x: (container.width - fitted.width) / 2, y: top,
                       width: fitted.width, height: fitted.height)
        navigation = CGRect(x: video.minX, y: video.maxY, width: video.width, height: nav)
    }
}

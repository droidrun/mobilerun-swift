// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import SwiftUI
import UIKit
import Testing
import MobilerunProtocol
@testable import MobilerunStreamCore
@testable import MobilerunStream

/// A navigation slot whose frame the tests can read back.
private final class RowProbeView: UIView {}
private struct RowProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> RowProbeView { RowProbeView() }
    func updateUIView(_ view: RowProbeView, context: Context) {}
}

@Suite @MainActor struct DeviceStreamLayoutTests {
    private struct Frames { var video: CGRect; var row: CGRect? }

    private func session(_ size: VideoSize?) throws -> DeviceStreamSession {
        guard let size else { return DeviceStreamSession(credentials: { nil }) }
        let session = DeviceStreamSession(engine: try SessionHarness().engine, videoSize: size)
        session.presentForTesting(.connected)
        return session
    }
    private func stream(_ session: DeviceStreamSession, rowHeight: CGFloat?, state: String? = nil)
        -> some View {
        var slots = StreamSlots()
        if let rowHeight {
            slots.navigation = { _ in AnyView(RowProbe().frame(height: rowHeight)) }
        }
        return DeviceStream(session: session, slots: slots, deviceState: state).ignoresSafeArea()
    }
    private func measure<V: View>(_ view: V, in size: CGSize) async -> (UIHostingController<V>, Frames?) {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        for _ in 0..<12 { host.view.layoutIfNeeded(); await drain() }
        guard let video: DeviceStreamUIView = find(host.view) else { return (host, nil) }
        let row: RowProbeView? = find(host.view)
        return (host, Frames(video: video.convert(video.bounds, to: host.view),
                             row: row.map { $0.convert($0.bounds, to: host.view) }))
    }
    private func find<T: UIView>(_ view: UIView) -> T? {
        if let match = view as? T { return match }
        return view.subviews.lazy.compactMap { find($0) as T? }.first
    }

    @Test func wideFrameFitsTheWidthAndTheRowSitsUnderIt() async throws {
        let live = try session(VideoSize(width: 1920, height: 1080))
        defer { live.close() }
        let (host, frames) = await measure(stream(live, rowHeight: 36), in: CGSize(width: 1000, height: 800))
        defer { host.view.window?.isHidden = true }
        let f = try #require(frames)
        let row = try #require(f.row)
        #expect(abs(f.video.width - 1000) <= 1)
        #expect(abs(f.video.height - 562.5) <= 1)
        #expect(abs(row.minY - f.video.maxY) <= 1)
        #expect(abs(row.width - f.video.width) <= 1)
    }
    @Test func portraitFrameInAWideContainerKeepsTheRatioAndTheRowWidth() async throws {
        let live = try session(VideoSize(width: 360, height: 800))
        defer { live.close() }
        let (host, frames) = await measure(stream(live, rowHeight: 36), in: CGSize(width: 1000, height: 800))
        defer { host.view.window?.isHidden = true }
        let f = try #require(frames)
        let row = try #require(f.row)
        #expect(abs(f.video.width / f.video.height - 0.45) < 0.005)
        #expect(abs(row.width - f.video.width) <= 1)
        #expect(abs(row.minY - f.video.maxY) <= 1)
        #expect(abs(f.video.height - 764) <= 1)
    }
    @Test func theNavigationBudgetIsTheMeasuredSlotHeight() async throws {
        let live = try session(VideoSize(width: 360, height: 800))
        defer { live.close() }
        let (tall, tallFrames) = await measure(stream(live, rowHeight: 100), in: CGSize(width: 1000, height: 800))
        defer { tall.view.window?.isHidden = true }
        #expect(abs(try #require(tallFrames).video.height - 700) <= 1)
        let (none, noneFrames) = await measure(stream(live, rowHeight: 0), in: CGSize(width: 1000, height: 800))
        defer { none.view.window?.isHidden = true }
        #expect(abs(try #require(noneFrames).video.height - 800) <= 1)
    }
    @Test func aNewTargetStartsAtTheDefaultRatioUntilItsSizeIsKnown() async throws {
        let first = try session(VideoSize(width: 360, height: 800))
        let second = try session(nil)
        defer { first.close(); second.close() }
        second.presentForTesting(.connected)
        let (host, before) = await measure(stream(first, rowHeight: 36), in: CGSize(width: 1000, height: 800))
        defer { host.view.window?.isHidden = true }
        #expect(abs(try #require(before).video.width / before!.video.height - 0.45) < 0.005)
        host.rootView = stream(second, rowHeight: 36)
        for _ in 0..<12 { host.view.layoutIfNeeded(); await drain() }
        let video: DeviceStreamUIView = try #require(find(host.view))
        let rect = video.convert(video.bounds, to: host.view)
        #expect(abs(rect.width / rect.height - 9.0 / 20.0) < 0.005)
    }
}
#endif

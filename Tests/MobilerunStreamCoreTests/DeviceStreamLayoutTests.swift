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
/// 40 points tall from 500 points wide, 60 from 340, else 100: the height depends on the fitted width,
/// so a 0.45 portrait frame uses both of its passes (60 → 100) before the ratio changes.
@available(iOS 16.0, *)
private struct NarrowTallRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let height: CGFloat = width >= 500 ? 40 : (width >= 340 ? 60 : 100)
        return CGSize(width: width, height: height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.forEach { $0.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
    }
}
private struct RowProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> RowProbeView { RowProbeView() }
    func updateUIView(_ view: RowProbeView, context: Context) {}
}

@Suite @MainActor struct DeviceStreamLayoutTests {
    private static var windows: [UIWindow] = []
    private struct Frames { var video: CGRect; var row: CGRect? }

    private func session(_ size: VideoSize?) throws -> DeviceStreamSession {
        guard let size else { return DeviceStreamSession(credentials: { nil }) }
        let session = DeviceStreamSession(engine: try SessionHarness().engine, videoSize: size)
        session.presentForTesting(.connected)
        return session
    }
    @available(iOS 16.0, *)
    private func stream(_ session: DeviceStreamSession, rowHeight: CGFloat?, state: String? = nil,
                        showsNavigation: Bool = true, widthDependentRow: Bool = false) -> some View {
        var slots = StreamSlots()
        if widthDependentRow {
            slots.navigation = { _ in AnyView(NarrowTallRow() { RowProbe() }) }
        } else if let rowHeight {
            slots.navigation = { _ in AnyView(RowProbe().frame(height: rowHeight)) }
        }
        return DeviceStream(session: session, showsNavigation: showsNavigation, slots: slots,
                            deviceState: state).ignoresSafeArea()
    }
    private func relayout(_ host: UIViewController) async {
        for _ in 0..<12 { host.view.layoutIfNeeded(); await drain() }
    }
    private func frames(_ host: UIViewController) throws -> Frames {
        let video: DeviceStreamUIView = try #require(find(host.view))
        let row: RowProbeView? = find(host.view)
        return Frames(video: video.convert(video.bounds, to: host.view),
                      row: row.map { $0.convert($0.bounds, to: host.view) })
    }
    private func measure<V: View>(_ view: V, in size: CGSize) async -> (UIHostingController<V>, Frames?) {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = host
        window.isHidden = false
        Self.windows.append(window)  // a window that is released stops updating its content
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

    @available(iOS 16.0, *)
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
    @available(iOS 16.0, *)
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
    @available(iOS 16.0, *)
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
    private func inside(_ f: Frames, _ container: CGSize) -> Bool {
        guard let row = f.row else { return false }
        return f.video.minY >= -1 && row.maxY <= container.height + 1 && abs(row.minY - f.video.maxY) <= 1
    }
    @available(iOS 16.0, *)
    @Test func hidingAndShowingTheRowBudgetsItAgain() async throws {
        let live = try session(VideoSize(width: 360, height: 800))
        defer { live.close() }
        let container = CGSize(width: 1000, height: 800)
        let (host, first) = await measure(stream(live, rowHeight: 36), in: container)
        defer { host.view.window?.isHidden = true }
        #expect(abs(try #require(first).video.height - 764) <= 1)
        host.rootView = stream(live, rowHeight: 36, showsNavigation: false)
        await relayout(host)
        #expect(abs(try frames(host).video.height - 800) <= 1)
        host.rootView = stream(live, rowHeight: 36)
        await relayout(host)
        let shown = try frames(host)
        #expect(abs(shown.video.height - 764) <= 1)
        #expect(inside(shown, container))
    }
    @available(iOS 16.0, *)
    @Test func aWidthDependentRowIsBudgetedAfterTheVideoRatioChanges() async throws {
        let portrait = try session(VideoSize(width: 360, height: 800))
        let wider = try session(VideoSize(width: 800, height: 1000))
        defer { portrait.close(); wider.close() }
        let container = CGSize(width: 1000, height: 800)
        let start = stream(portrait, rowHeight: nil, widthDependentRow: true)
        let (host, first) = await measure(start, in: container)
        defer { host.view.window?.isHidden = true }
        #expect(inside(try #require(first), container))
        host.rootView = stream(wider, rowHeight: nil, widthDependentRow: true)
        await relayout(host)
        let changed = try frames(host)
        #expect(inside(changed, container))
        #expect(abs(changed.video.height - 760) <= 1)
        #expect(abs(try #require(changed.row).height - 40) <= 1)
    }
    @available(iOS 16.0, *)
    @Test func defaultKeysStayInsideANarrowRow() async throws {
        let live = try session(VideoSize(width: 360, height: 800))
        defer { live.close() }
        // Fitted width is 92 points: the row must hold three separate keys inside it.
        let runs = try keyRuns(of: DeviceStream(session: live), in: CGSize(width: 1000, height: 240))
        #expect(runs.keys.count == 3)
        #expect(zip(runs.keys, runs.keys.dropFirst()).allSatisfy { $0.upperBound < $1.lowerBound })
        let bar = try #require(runs.bar)
        #expect(runs.keys.allSatisfy { $0.lowerBound >= bar.lowerBound && $0.upperBound <= bar.upperBound })
        #expect(bar.count < 100)
    }
    @available(iOS 16.0, *)
    @Test func stoppedPillTakesTheThemeTypography() throws {
        let stopped = DeviceStreamSession(credentials: { nil })
        let size = CGSize(width: 400, height: 300)
        func pillWidth(_ theme: StreamTheme) throws -> Int {
            let view = DeviceStream(session: stopped, deviceState: "stopped").streamTheme(theme)
            return try pixelRows(of: view, in: size, rows: 260..<300).filter { $0.bright }.count
        }
        let large = try pillWidth(StreamTheme.dark.with { $0.typography = .system(size: 30) })
        let normal = try pillWidth(.dark)
        #expect(large > normal + 20)
    }

    private struct Pixel { var red: Int; var green: Int; var blue: Int
        var bright: Bool { red > 60 && green > 60 && blue > 60 } }
    @available(iOS 16.0, *)
    private func pixelRows(of view: some View, in size: CGSize, rows: Range<Int>) throws -> [Pixel] {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height)
            .background(Color.black).environment(\.colorScheme, .dark))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return rows.flatMap { row in (0..<image.width).map { column in
            let at = (row * image.width + column) * 4
            return Pixel(red: Int(data[at]), green: Int(data[at + 1]), blue: Int(data[at + 2]))
        } }
    }
    /// Horizontal runs of bright icon pixels and the extent of the dark bar, in the row band's middle line.
    @available(iOS 16.0, *)
    private func keyRuns(of view: some View, in size: CGSize) throws
        -> (keys: [ClosedRange<Int>], bar: ClosedRange<Int>?) {
        let line = Int(size.height) - 18
        let pixels = try pixelRows(of: view.background(Color.blue), in: size, rows: line..<(line + 1))
        var keys: [ClosedRange<Int>] = []
        var start: Int?
        for (index, pixel) in pixels.enumerated() {
            if pixel.bright, start == nil { start = index }
            if !pixel.bright, let from = start { keys.append(from...(index - 1)); start = nil }
        }
        let dark = pixels.indices.filter { pixels[$0].blue < 40 }
        return (keys, dark.first.flatMap { low in dark.last.map { low...$0 } })
    }
    @available(iOS 16.0, *)
    @Test func aNewTargetStartsAtTheDefaultRatioUntilItsSizeIsKnown() async throws {
        let first = try session(VideoSize(width: 1080, height: 1920))
        let second = try session(nil)
        defer { first.close(); second.close() }
        second.presentForTesting(.connected)
        let (host, before) = await measure(stream(first, rowHeight: 36), in: CGSize(width: 1000, height: 800))
        defer { host.view.window?.isHidden = true }
        let shown = try #require(before).video
        #expect(abs(shown.width / shown.height - 0.5625) < 0.005)
        host.rootView = stream(second, rowHeight: 36)
        for _ in 0..<12 { host.view.layoutIfNeeded(); await drain() }
        let video: DeviceStreamUIView = try #require(find(host.view))
        let rect = video.convert(video.bounds, to: host.view)
        #expect(abs(rect.width / rect.height - 9.0 / 20.0) < 0.005)
    }
}
#endif

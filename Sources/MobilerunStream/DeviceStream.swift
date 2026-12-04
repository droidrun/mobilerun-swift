// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import SwiftUI
import MobilerunStreamCore

/// Stream context shared by placeholder/unavailable slots.
@MainActor public struct StreamOverlayState {
    public var status: StreamStatus
    public var hasVideo: Bool
    public var labels: StreamLabels
    public var retry: () -> Void
    /// Latest failed attempt, for slots that explain why the stream is not live.
    public var error: StreamConnectionError?
    public init(status: StreamStatus = .connecting, labels: StreamLabels,
                hasVideo: Bool = false, error: StreamConnectionError? = nil, retry: @escaping () -> Void) {
        self.status = status; self.labels = labels; self.hasVideo = hasVideo; self.error = error; self.retry = retry
    }
}
@MainActor public struct StreamNavigationState {
    public var canControl: Bool
    public var onAction: (SystemKey) -> Void
    public init(canControl: Bool = true, onAction: @escaping (SystemKey) -> Void) {
        self.canControl = canControl; self.onAction = onAction
    }
}
/// Slots always contain their defaults. Builders inherit the stream's labels/theme.
@MainActor public struct StreamSlots: StreamCustomizable {
    public var placeholder: (StreamOverlayState) -> AnyView
    public var unavailable: (StreamOverlayState) -> AnyView
    public var navigation: (StreamNavigationState) -> AnyView
    public init(
        placeholder: @escaping (StreamOverlayState) -> AnyView = { AnyView(StreamPlaceholder(state: $0)) },
        unavailable: @escaping (StreamOverlayState) -> AnyView = { AnyView(StreamUnavailableView(state: $0)) },
        navigation: @escaping (StreamNavigationState) -> AnyView = { AnyView(StreamNavigationBar(state: $0)) }
    ) {
        self.placeholder = placeholder; self.unavailable = unavailable; self.navigation = navigation
    }
}

/// White-label stream chrome. The host owns start/close; this view owns visible-lifetime wake observation.
@MainActor public struct DeviceStream: View {
    @ObservedObject private var session: DeviceStreamSession
    @StateObject private var lifecycle: StreamLifecycleAdapter
    @State private var defaultHandle = DeviceStreamHandle()
    /// Measured height of the navigation slot; zero for an empty slot.
    @State private var navigation = NavigationMeasure()
    private let suppliedHandle: DeviceStreamHandle?
    @Environment(\.streamTheme) private var theme
    @Environment(\.streamLabels) private var labels
    private let hasControl: Bool
    private let showsPublishControls: Bool
    private let showsNavigation: Bool
    private let slots: StreamSlots
    private let deviceState: String?
    private let showsResumeButton: Bool
    private let onResume: (@MainActor () async throws -> Void)?
    /// `deviceState` is the API state of the device; `"stopped"` shows the stopped view. `onResume`
    /// runs when the user taps Play. The session stays host-owned and is never closed here.
    public init(session: DeviceStreamSession, hasControl: Bool = true,
                showsNavigation: Bool = true, slots: StreamSlots = StreamSlots(),
                handle: DeviceStreamHandle? = nil, deviceState: String? = nil,
                showsResumeButton: Bool = true, onResume: (@MainActor () async throws -> Void)? = nil) {
        self.init(session: session, hasControl: hasControl, showsNavigation: showsNavigation,
                  slots: slots, handle: handle, showsPublishControls: true, deviceState: deviceState,
                  showsResumeButton: showsResumeButton, onResume: onResume)
    }
    public init(session: DeviceStreamSession, hasControl: Bool = true,
                showsNavigation: Bool = true, slots: StreamSlots = StreamSlots(),
                handle: DeviceStreamHandle? = nil, showsPublishControls: Bool = true,
                deviceState: String? = nil, showsResumeButton: Bool = true,
                onResume: (@MainActor () async throws -> Void)? = nil) {
        self.deviceState = deviceState; self.showsResumeButton = showsResumeButton
        self.onResume = onResume
        self.session = session; self.hasControl = hasControl
        self.showsPublishControls = showsPublishControls
        self.showsNavigation = showsNavigation; self.slots = slots; self.suppliedHandle = handle
        _lifecycle = StateObject(wrappedValue: StreamLifecycleAdapter(session: session))
    }
    public var body: some View {
        let handle = suppliedHandle ?? defaultHandle
        let presentation = StreamPresentation(status: session.status, hasControl: hasControl,
            isClosed: session.isClosed, deviceState: deviceState, showsNavigation: showsNavigation,
            controlOpen: session.controlOpen)
        GeometryReader { proxy in
            let rowHeight = presentation.showsNavigation ? navigation.height : 0
            let cycle = NavigationMeasure.Key(container: proxy.size, streaming: presentation.isStreaming,
                target: ObjectIdentifier(session), video: session.videoSize)
            let box = presentation.isStreaming ? StreamStageLayout(
                container: proxy.size, navigationHeight: rowHeight, size: session.videoSize) : nil
            VStack(spacing: 0) {
                stage(presentation, handle: handle)
                    .frame(minWidth: box?.video.width, maxWidth: box?.video.width ?? .infinity,
                           minHeight: box?.video.height, maxHeight: box?.video.height ?? .infinity)
                if presentation.showsNavigation {
                    slots.navigation(StreamNavigationState(canControl: presentation.navigationEnabled,
                                                           onAction: handle.sendSystemKey))
                        .frame(maxWidth: box?.navigation.width ?? .infinity)
                        .background(GeometryReader { row in
                            let sample = NavigationMeasure.Sample(height: row.size.height, key: cycle)
                            Color.clear.preference(key: NavigationHeightKey.self, value: sample)
                        })
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .onPreferenceChange(NavigationHeightKey.self) { sample in
                // The sample carries the inputs of the render that measured it, so a measurement is
                // never attributed to an older cycle. No sample means the row is not shown.
                guard let sample else { return }
                navigation.record(sample)
            }
        }
        .font(theme.typography).foregroundColor(theme.foreground)
        .onAppear { lifecycle.rebind(session: session); lifecycle.start() }
        .onChange(of: ObjectIdentifier(session)) { _ in lifecycle.rebind(session: session) }
        .onDisappear {
            lifecycle.stop()
            session.disconnectPublishForView()
        }
    }
}

/// Bounded measurement of the navigation slot. The row is measured at the fitted width, so a changed
/// height fits once more. Each cycle (one set of layout inputs) allows at most two such passes; a new
/// container size, stream state, target or video size starts a new cycle. Hidden rows are not measured.
struct NavigationMeasure: Equatable {
    struct Key: Equatable {
        let container: CGSize
        let streaming: Bool
        let target: ObjectIdentifier
        let video: VideoSize?
    }
    struct Sample: Equatable {
        let height: CGFloat
        let key: Key
    }
    static let maxPasses = 2
    private(set) var height: CGFloat = 0
    private var key: Key?
    private var passes = 0
    mutating func record(_ sample: Sample) {
        if key != sample.key {
            key = sample.key
            passes = 0
        }
        guard abs(sample.height - height) > 0.5, passes < Self.maxPasses else { return }
        passes += 1
        height = sample.height
    }
}

private struct NavigationHeightKey: PreferenceKey {
    static let defaultValue: NavigationMeasure.Sample? = nil
    static func reduce(value: inout NavigationMeasure.Sample?, nextValue: () -> NavigationMeasure.Sample?) {
        value = nextValue() ?? value
    }
}

extension DeviceStream {
    /// Video, placeholder, unavailable and stopped views stacked in one clipped area.
    @ViewBuilder fileprivate func stage(_ presentation: StreamPresentation, handle: DeviceStreamHandle)
        -> some View {
        let context = StreamOverlayState(status: session.status, labels: labels,
            hasVideo: session.videoSize != nil, error: session.lastError, retry: session.retry)
        ZStack {
            theme.background
            if presentation.showsStopped {
                DeviceStopped(deviceState: deviceState, labels: labels,
                              showsResumeButton: showsResumeButton, onResume: onResume,
                              target: ObjectIdentifier(session))
            } else {
                DeviceStreamView(session: session, hasControl: presentation.canControl, handle: handle)
            }
            if presentation.showsPlaceholder { slots.placeholder(context).allowsHitTesting(false) }
            if presentation.showsUnavailable { slots.unavailable(context) }
        }
        .overlay(alignment: .bottom) {
            let publish = PublishPresentation(capabilities: session.publishCapabilities,
                cameraSupported: session.supportsPublishCamera, shown: showsPublishControls,
                phase: session.publishState.phase, reason: session.publishState.reason)
            if publish.visible && !presentation.showsStopped {
                StreamPublishPill(session: session, presentation: publish).padding(16)
            }
        }.clipped()
    }
}

/// Small spinner and label; its parent controls placement.
@MainActor public struct StreamStatusPill: View {
    @Environment(\.streamTheme) private var theme
    public var label: String
    public init(label: String) { self.label = label }
    public var body: some View {
        HStack(spacing: 10) {
            ProgressView().progressViewStyle(.circular).tint(theme.mutedForeground).scaleEffect(0.75)
            Text(label)
        }
        .font(theme.typography).foregroundColor(theme.mutedForeground)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .modifier(StreamSurfaceModifier(shape: Capsule(), fill: theme.card))
        .accessibilityElement(children: .combine)
    }
}
@MainActor public struct StreamPlaceholder: View {
    @Environment(\.streamTheme) private var theme
    public var state: StreamOverlayState
    public init(state: StreamOverlayState) { self.state = state }
    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            if !state.hasVideo {
                Image(systemName: "iphone").font(.system(size: 48)).foregroundColor(theme.mutedForeground.opacity(0.3))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityIdentifier("stream-phone-placeholder")
            }
            StreamStatusPill(label: state.labels.statusLabel(state.status, error: state.error)).padding(16)
        }
        // An opaque backing prevents native glass from sampling retained reconnecting video.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background)
    }
}
@MainActor public struct StreamUnavailableView: View {
    @Environment(\.streamTheme) private var theme
    public var state: StreamOverlayState
    public init(state: StreamOverlayState) { self.state = state }
    public var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.slash").font(.system(size: 40)).opacity(0.5)
            Text(state.labels.unavailable)
            Button(action: state.retry) { Label(state.labels.retry, systemImage: "arrow.clockwise") }
                .modifier(StreamChromeButton(kind: .primary))
        }.padding(24)
            .modifier(StreamSurfaceModifier(shape: RoundedRectangle(cornerRadius: theme.cardRadius), fill: theme.card))
            .font(theme.typography).foregroundColor(theme.mutedForeground)
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(theme.background)
    }
}
@MainActor public struct StreamNavigationBar: View {
    @Environment(\.streamLabels) private var labels
    public var state: StreamNavigationState
    public init(state: StreamNavigationState) { self.state = state }
    public var body: some View {
        HStack(spacing: 0) {
            key(.back, symbol: "chevron.left", label: labels.back)
            key(.home, symbol: "circle", label: labels.home)
            key(.recent, symbol: "square", label: labels.recent)
        }
        .padding(.horizontal, 4).padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.95))
    }
    private func key(_ key: SystemKey, symbol: String, label: String) -> some View {
        Button { if state.canControl { state.onAction(key) } } label: {
            Image(systemName: symbol).font(.system(size: 14))
                .frame(maxWidth: 28, maxHeight: 28).aspectRatio(1, contentMode: .fit)
                .contentShape(Circle())
        }
        .buttonStyle(StreamNavigationKeyStyle())
        .frame(maxWidth: .infinity)
        .accessibilityLabel(label).disabled(!state.canControl)
    }
}
/// Cloud look: fixed colours that do not follow `StreamTheme`.
private struct StreamNavigationKeyStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(Color.white.opacity(enabled ? 0.55 : 0.3))
            .background(Circle().fill(Color.white.opacity(configuration.isPressed ? 0.1 : 0)))
    }
}
#endif

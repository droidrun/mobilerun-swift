// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import SwiftUI
import MobilerunStreamCore

/// Black screen with a status pill and, when allowed, a Play button. Tapping Play calls `onResume`
/// once; "Starting" shows until `onResume` settles or `deviceState` changes. A settle of a resume
/// that started for an earlier `target` is ignored.
@MainActor struct DeviceStopped: View {
    let deviceState: String?
    let labels: StreamLabels
    let showsResumeButton: Bool
    let onResume: (@MainActor () async throws -> Void)?
    let target: ObjectIdentifier
    @Environment(\.streamTheme) private var theme
    @State private var progress = ResumeProgress()
    @State private var task: Task<Void, Never>?

    var body: some View {
        let play = StoppedPresentation(showsResumeButton: showsResumeButton,
                                       hasResumeAction: onResume != nil, resuming: progress.resuming)
        ZStack(alignment: .bottomLeading) {
            Color.black
            if play.showsResume { resumeButton.frame(maxWidth: .infinity, maxHeight: .infinity) }
            pill.padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: deviceState) { _ in progress.reset() }
        .onChange(of: target) { _ in progress.reset() }
        .onDisappear { task?.cancel() }
    }

    private var resumeButton: some View {
        Button(action: resume) {
            Image(systemName: "play.fill").font(.system(size: 24)).foregroundColor(.black)
                .frame(width: 56, height: 56).background(Circle().fill(Color.white))
                .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(labels.resume)
    }

    private var pill: some View {
        HStack(spacing: 8) {
            if progress.resuming {
                ProgressView().progressViewStyle(.circular).tint(pillContent).scaleEffect(0.75)
                Text(labels.starting)
            } else {
                Image(systemName: "power").font(.system(size: 14))
                Text(labels.stopped)
            }
        }
        .font(theme.typography).foregroundColor(pillContent)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.8)))
        .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var pillContent: Color { Color.white.opacity(0.7) }

    private func resume() {
        guard let onResume else { return }
        guard let ticket = progress.begin() else { return }
        task = Task { @MainActor in
            do { try await onResume() } catch {}
            progress.settle(ticket)
        }
    }
}
#endif

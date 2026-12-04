// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

import Testing
@testable import MobilerunStreamCore

@Test("Control open follows the current peer's control channel") @MainActor
func controlOpenFollowsTheControlChannel() async throws {
    let h = try SessionHarness()
    defer { h.engine.close() }
    var reported: [Bool] = []
    h.engine.onControlOpen = { reported.append($0) }
    try await h.connected()
    #expect(!h.engine.controlOpen)
    h.peers[0].onEvent?(.channel(id: 2, open: true))
    #expect(!h.engine.controlOpen)
    h.peers[0].onEvent?(.channel(id: 1, open: true))
    #expect(h.engine.controlOpen)
    h.peers[0].onEvent?(.channel(id: 1, open: false))
    #expect(!h.engine.controlOpen)
    #expect(reported == [true, false])
}

@Test("A late event of a retired peer cannot change control open") @MainActor
func lateEventOfARetiredPeerIsIgnored() async throws {
    let h = try SessionHarness()
    defer { h.engine.close() }
    try await h.connected()
    let retired = h.peers[0].onEvent
    h.peers[0].onEvent?(.channel(id: 1, open: true))
    #expect(h.engine.controlOpen)
    h.peers[0].onEvent?(.state(.failed))
    #expect(!h.engine.controlOpen)
    h.clock.advance(to: 1000)
    // The reconnect fetches fresh credentials and may mount once more; use the attempt that survives.
    await settle { h.credentialCalls == 2 }
    await drain()
    let socket = try #require(h.sockets.last)
    let known = h.peers.count
    socket.onEvent?(.opened)
    try socket.receive(h.object("server-rtc-configuration"))
    await settle { h.peers.count == known + 1 }
    let current = try #require(h.peers.last)
    current.onEvent?(.channel(id: 1, open: true))
    #expect(h.engine.controlOpen)
    retired?(.channel(id: 1, open: false))
    #expect(h.engine.controlOpen)
    retired?(.channel(id: 1, open: true))
    current.onEvent?(.channel(id: 1, open: false))
    #expect(!h.engine.controlOpen)
}

@Test("Closing the session ends control open and later events cannot reopen it") @MainActor
func controlOpenEndsOnCloseAndStaysEnded() async throws {
    let h = try SessionHarness()
    defer { h.engine.close() }
    try await h.connected()
    let late = h.peers[0].onEvent
    h.peers[0].onEvent?(.channel(id: 1, open: true))
    #expect(h.engine.controlOpen)
    h.engine.close()
    #expect(!h.engine.controlOpen)
    late?(.channel(id: 1, open: true))
    h.peers[0].onEvent?(.channel(id: 1, open: true))
    #expect(!h.engine.controlOpen)
}

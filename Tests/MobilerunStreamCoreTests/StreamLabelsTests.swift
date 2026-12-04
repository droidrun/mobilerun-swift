// Copyright 2026 Mobilerun
// SPDX-License-Identifier: Apache-2.0

import Testing
@testable import MobilerunStream

@Suite struct StreamLabelsTests {
    @Test func stoppedLabelDefaults() {
        let labels = StreamLabels()
        #expect(labels.resume == "Resume device")
        #expect(labels.stopped == "Device stopped")
        #expect(labels.starting == "Starting")
    }
    @Test func oldInitializerCallsKeepFieldMeanings() {
        let labels = StreamLabels(connecting: "a", reconnecting: "b", reconnectingAttempt: "c",
                                  disconnected: "d", unavailable: "e", retry: "f", back: "g", home: "h",
                                  recent: "i", microphone: "j", camera: "k", stopMicrophone: "l",
                                  stopCamera: "m", publishStarting: "n", publishPermissionDenied: "o",
                                  publishNotAllowed: "p", publishFailed: "q")
        #expect(labels.publishFailed == "q")
        #expect(labels.back == "g")
        #expect(labels.resume == "Resume device")
    }
}

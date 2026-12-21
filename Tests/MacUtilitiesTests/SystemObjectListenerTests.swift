import CoreAudio
import Testing
@testable import MacUtilities

/// Listens to the real CoreAudio on its power hint, a property each process sets for itself, so no device and no setting of the Mac changes.
@MainActor
struct SystemObjectListenerTests {
    @Test
    func stoppingRemovesTheListenerFromCoreAudio() async throws {
        let restarted = SystemObjectListener(properties: [kAudioHardwarePropertyPowerHint])
        let control = SystemObjectListener(properties: [kAudioHardwarePropertyPowerHint])
        var restartedChanges: [[AudioObjectPropertySelector]] = []
        var controlChangeCount = 0
        for _ in 0..<4 {
            restarted.start { restartedChanges.append($0) }
            restarted.stop()
        }
        restarted.start { restartedChanges.append($0) }
        control.start { _ in controlChangeCount += 1 }

        setPowerHint(1)
        try await waitForOutsideEvent { controlChangeCount == 1 }
        await letMainQueueRun()
        #expect(restartedChanges == [[kAudioHardwarePropertyPowerHint]], "An earlier listening still ran")

        restarted.stop()
        setPowerHint(0)
        try await waitForOutsideEvent { controlChangeCount == 2 }
        await letMainQueueRun()
        #expect(restartedChanges.count == 1, "The stopped listener still ran")
        control.stop()
    }

    private func setPowerHint(_ powerHint: UInt32) {
        var address = buildAddress(kAudioHardwarePropertyPowerHint)
        var powerHint = powerHint
        let status = AudioObjectSetPropertyData(systemObjectID, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &powerHint)
        #expect(status == noErr)
    }
}

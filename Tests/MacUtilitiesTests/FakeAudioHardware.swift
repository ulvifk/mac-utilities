import CoreAudio
import Testing
@testable import MacUtilities

/// Devices 10, 20 and 30, all live inputs, with 10 the default. A device's UID and name are "input-<id>". A requested default only takes
/// effect once a test changes defaultInputDeviceID and calls notify, as CoreAudio confirms a change later. Listening twice, or stopping
/// without listening, fails the test.
final class FakeAudioHardware: AudioHardware {
    var deviceIDs: [AudioDeviceID] = [10, 20, 30]
    var outputOnlyDeviceIDs: [AudioDeviceID] = []
    var neverDefaultDeviceIDs: [AudioDeviceID] = []
    var inactiveDeviceIDs: [AudioDeviceID] = []
    var defaultInputDeviceID: AudioDeviceID = 10
    var requestedDeviceID: AudioDeviceID?
    var setterStatus: OSStatus = noErr
    private var onChange: (([AudioObjectPropertySelector]) -> Void)?

    var isListenedTo: Bool {
        return onChange != nil
    }

    func getDeviceIDs() -> [AudioDeviceID] {
        return deviceIDs
    }

    func getDefaultInputDeviceID() -> AudioDeviceID {
        return defaultInputDeviceID
    }

    func setDefaultInputDevice(_ id: AudioDeviceID) -> OSStatus {
        requestedDeviceID = id
        return setterStatus
    }

    func hasInputStreams(_ id: AudioDeviceID) -> Bool {
        return !outputOnlyDeviceIDs.contains(id)
    }

    func canBeDefaultInput(_ id: AudioDeviceID) -> Bool {
        return !neverDefaultDeviceIDs.contains(id)
    }

    func isAlive(_ id: AudioDeviceID) -> Bool {
        return !inactiveDeviceIDs.contains(id)
    }

    func getUID(_ id: AudioDeviceID) -> String? {
        return "input-\(id)"
    }

    func getName(_ id: AudioDeviceID) -> String? {
        return "input-\(id)"
    }

    func startListening(_ onChange: @escaping ([AudioObjectPropertySelector]) -> Void) {
        #expect(!isListenedTo, "Listened to the hardware twice")
        self.onChange = onChange
    }

    func stopListening() {
        #expect(isListenedTo, "Stopped listening without listening")
        onChange = nil
    }

    /// Reports one changed property to the listener, as CoreAudio does.
    func notify(_ selector: AudioObjectPropertySelector, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let onChange = try #require(onChange, "Nothing listened for the hardware change", sourceLocation: sourceLocation)
        onChange([selector])
    }
}

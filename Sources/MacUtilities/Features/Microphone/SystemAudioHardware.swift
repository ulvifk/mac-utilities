import CoreAudio
import Foundation

let systemObjectID = AudioObjectID(kAudioObjectSystemObject)

final class SystemAudioHardware: AudioHardware {
    private let listener = SystemObjectListener(properties: [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultInputDevice])

    func getDeviceIDs() -> [AudioDeviceID] {
        var address = buildAddress(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        let sizeStatus = AudioObjectGetPropertyDataSize(systemObjectID, &address, 0, nil, &size)
        precondition(sizeStatus == noErr, "Couldn't read audio device list size: \(sizeStatus)")

        var deviceIDs = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        let devicesStatus = deviceIDs.withUnsafeMutableBytes { buffer in
            AudioObjectGetPropertyData(systemObjectID, &address, 0, nil, &size, buffer.baseAddress!)
        }
        precondition(devicesStatus == noErr, "Couldn't read audio devices: \(devicesStatus)")

        return deviceIDs
    }

    func getDefaultInputDeviceID() -> AudioDeviceID {
        return getUInt32Property(kAudioHardwarePropertyDefaultInputDevice, of: systemObjectID)!
    }

    func setDefaultInputDevice(_ id: AudioDeviceID) -> OSStatus {
        var address = buildAddress(kAudioHardwarePropertyDefaultInputDevice)
        var deviceID = id

        return AudioObjectSetPropertyData(systemObjectID, &address, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &deviceID)
    }

    func hasInputStreams(_ id: AudioDeviceID) -> Bool {
        var address = buildAddress(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput)
        var size: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size)
        if status != noErr { return false }

        return size > 0
    }

    func canBeDefaultInput(_ id: AudioDeviceID) -> Bool {
        return getUInt32Property(kAudioDevicePropertyDeviceCanBeDefaultDevice, scope: kAudioObjectPropertyScopeInput, of: id) == 1
    }

    func isAlive(_ id: AudioDeviceID) -> Bool {
        return getUInt32Property(kAudioDevicePropertyDeviceIsAlive, of: id) == 1
    }

    func getUID(_ id: AudioDeviceID) -> String? {
        return getStringProperty(kAudioDevicePropertyDeviceUID, of: id)
    }

    func getName(_ id: AudioDeviceID) -> String? {
        return getStringProperty(kAudioObjectPropertyName, of: id)
    }

    func startListening(_ onChange: @escaping ([AudioObjectPropertySelector]) -> Void) {
        listener.start(onChange)
    }

    func stopListening() {
        listener.stop()
    }

    private func getUInt32Property(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        of id: AudioObjectID
    ) -> UInt32? {
        var address = buildAddress(selector, scope: scope)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        if status != noErr { return nil }
        return value
    }

    private func getStringProperty(_ selector: AudioObjectPropertySelector, of id: AudioObjectID) -> String? {
        var address = buildAddress(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        if status != noErr { return nil }
        return value!.takeRetainedValue() as String
    }
}

func buildAddress(
    _ selector: AudioObjectPropertySelector,
    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
) -> AudioObjectPropertyAddress {
    return AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

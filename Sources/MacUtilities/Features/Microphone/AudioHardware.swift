import CoreAudio

/// The CoreAudio properties SystemAudioInput reads, sets and observes, so its selection logic runs without real hardware.
protocol AudioHardware {
    /// Every audio device, inputs and outputs alike.
    func getDeviceIDs() -> [AudioDeviceID]
    func getDefaultInputDeviceID() -> AudioDeviceID
    /// Asks for the change; the default input changes once its listener reports it, or not at all.
    func setDefaultInputDevice(_ id: AudioDeviceID) -> OSStatus
    func hasInputStreams(_ id: AudioDeviceID) -> Bool
    /// False for some virtual and aggregate devices, which record but can never be the Mac's default input.
    func canBeDefaultInput(_ id: AudioDeviceID) -> Bool
    func isAlive(_ id: AudioDeviceID) -> Bool
    /// Stable across reconnects, unlike the device ID; nil when the device is gone.
    func getUID(_ id: AudioDeviceID) -> String?
    func getName(_ id: AudioDeviceID) -> String?
    /// Calls onChange on the main queue with the changed properties whenever the device list or the default input changes, until stopListening.
    func startListening(_ onChange: @escaping ([AudioObjectPropertySelector]) -> Void)
    func stopListening()
}

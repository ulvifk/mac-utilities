import Combine
import CoreAudio
import os
import SwiftUI

final class MicrophoneFeature: Feature, ObservableObject {
    let identifier = "microphone"
    let displayName = "Microphone"
    let summary = "Chooses the Mac's default microphone from connected audio inputs."
    let iconSymbolName = "mic.fill"
    let iconGradient = Gradient(colors: [.cyan, .blue])

    private let audioInput: AudioInput

    @Published private(set) var inputDevices: [AudioInputDevice] = []
    @Published private var defaultInputDeviceID = AudioDeviceID(kAudioObjectUnknown)
    @Published private var session: MicrophoneSession?
    @Published private var errorMessage: String?
    @Published private var transition: Task<Void, Never>?

    private var isEnabled = false
    private var isTerminating = false

    init(audioInput: AudioInput) {
        self.audioInput = audioInput
    }

    func start() {
        if isTerminating { return }
        isEnabled = true
        if transition != nil { return }

        audioInput.startObserving { [weak self] in self?.refresh() }
        refresh()
    }

    func stop(because cause: FeatureStopCause) {
        isEnabled = false
        changeInput(to: nil)
    }

    @MainActor func prepareForTermination() async {
        isTerminating = true
        stop(because: .quit)
        await transition?.value
    }

    func buildSettingsSections() -> AnyView {
        return AnyView(MicrophoneSettingsView(feature: self))
    }

    func buildPopoverTile() -> AnyView? {
        return AnyView(MicrophoneTile(feature: self))
    }

    func selectInput(_ uid: String) {
        if !canSelect { return }
        changeInput(to: uid)
    }

    func restorePreviousInput() {
        if !canRestore { return }
        changeInput(to: nil)
    }

    var defaultInput: AudioInputDevice? {
        return inputDevices.first { $0.id == defaultInputDeviceID }
    }

    var isActive: Bool {
        return session != nil
    }

    var canSelect: Bool {
        if !isEnabled { return false }
        if transition != nil { return false }
        return !inputDevices.isEmpty
    }

    var canRestore: Bool {
        if !canSelect { return false }
        return isActive
    }

    var statusText: String {
        if transition != nil { return "Switching microphone…" }
        if let errorMessage { return errorMessage }
        guard let defaultInput else { return "No microphone selected" }
        return "Using \(defaultInput.name)"
    }

    private func changeInput(to uid: String?) {
        if transition != nil { return }

        transition = Task { @MainActor in
            if let uid {
                await selectInputDevice(uid)
                if !isEnabled { await turnOff() }
            } else {
                await turnOff()
            }

            if !isEnabled { audioInput.stopObserving() }
            transition = nil
        }
    }

    @MainActor private func selectInputDevice(_ uid: String) async {
        refresh()
        errorMessage = nil

        guard let input = inputDevices.first(where: { $0.uid == uid }) else { return }
        if defaultInput?.uid == uid { return }

        let previousInputUID: String?
        if let session {
            previousInputUID = session.previousInputUID
        } else {
            previousInputUID = defaultInput?.uid
        }

        let status = await audioInput.setDefaultInputDevice(input.id)
        if status != noErr {
            Logger.microphone.error("Input \(input.name, privacy: .public) not selected: error \(status, privacy: .public)")
            errorMessage = "Couldn't select microphone (error \(status))."
            return
        }

        session = MicrophoneSession(selectedInputUID: uid, previousInputUID: previousInputUID)
        Logger.microphone.notice("Input changed by the user's pick: \(input.name, privacy: .public)")
        refresh()
    }

    @MainActor private func turnOff() async {
        refresh()
        errorMessage = nil

        guard let session else { return }
        guard let previousInputUID = session.previousInputUID else {
            Logger.microphone.notice("Previous input not restored: there was none")
            errorMessage = "No previous microphone to restore. Choose another input."
            return
        }
        guard let restoredInput = inputDevices.first(where: { $0.uid == previousInputUID }) else {
            Logger.microphone.notice("Previous input not restored: it is disconnected")
            errorMessage = "Previous microphone disconnected. Choose another input."
            return
        }

        let status = await audioInput.setDefaultInputDevice(restoredInput.id)
        if status != noErr {
            Logger.microphone.error("Previous input \(restoredInput.name, privacy: .public) not restored: error \(status, privacy: .public)")
            errorMessage = "Couldn't restore previous microphone (error \(status))."
            return
        }

        self.session = nil
        Logger.microphone.notice("Input changed by a restore: \(restoredInput.name, privacy: .public)")
        refresh()
    }

    /// Publishes the current inputs.
    ///
    /// - An error is about the input it was reported with, so it goes once another input is the default.
    /// - A selection that no longer holds while no change of ours runs was replaced by the system or another app.
    private func refresh() {
        let previousDefaultInputUID = defaultInput?.uid
        inputDevices = audioInput.getInputDevices()
        defaultInputDeviceID = audioInput.getDefaultInputDeviceID()
        if defaultInput?.uid != previousDefaultInputUID { errorMessage = nil }

        guard let session else { return }
        if defaultInput?.uid == session.selectedInputUID { return }
        if transition == nil {
            Logger.microphone.notice("Input changed by the system: \(self.defaultInput?.name ?? "none", privacy: .public); the picked input is no longer the default")
        }
        self.session = nil
    }
}

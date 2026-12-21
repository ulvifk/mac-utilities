import CoreAudio
import Foundation

/// Listens to properties of CoreAudio's system object, one listening at a time.
///
/// Registers a C function because Swift passes a closure to AudioObjectAddPropertyListenerBlock and AudioObjectRemovePropertyListenerBlock as a
/// new block each time, even a @convention(block) one, so CoreAudio never finds the block to remove and still returns noErr. CoreAudio keeps an
/// unretained pointer and may be calling from its own thread as listening stops, so the listener must live on after stop.
final class SystemObjectListener {
    private let properties: [AudioObjectPropertySelector]

    private var onChange: (([AudioObjectPropertySelector]) -> Void)?

    init(properties: [AudioObjectPropertySelector]) {
        self.properties = properties
    }

    /// Calls onChange on the main queue with the properties that changed.
    func start(_ onChange: @escaping ([AudioObjectPropertySelector]) -> Void) {
        self.onChange = onChange
        for property in properties {
            var address = buildAddress(property)
            let status = AudioObjectAddPropertyListener(systemObjectID, &address, handlePropertyChange, Unmanaged.passUnretained(self).toOpaque())
            precondition(status == noErr, "Couldn't listen to audio property \(property): \(status)")
        }
    }

    func stop() {
        onChange = nil
        for property in properties {
            var address = buildAddress(property)
            let status = AudioObjectRemovePropertyListener(systemObjectID, &address, handlePropertyChange, Unmanaged.passUnretained(self).toOpaque())
            precondition(status == noErr, "Couldn't stop listening to audio property \(property): \(status)")
        }
    }

    /// A change reported before stop can arrive after it, when nobody listens any more.
    fileprivate func report(_ changedProperties: [AudioObjectPropertySelector]) {
        DispatchQueue.main.async { self.onChange?(changedProperties) }
    }
}

private let handlePropertyChange: AudioObjectPropertyListenerProc = { _, count, addresses, listener in
    let changedProperties = UnsafeBufferPointer(start: addresses, count: Int(count)).map { $0.mSelector }
    Unmanaged<SystemObjectListener>.fromOpaque(listener!).takeUnretainedValue().report(changedProperties)
    return noErr
}

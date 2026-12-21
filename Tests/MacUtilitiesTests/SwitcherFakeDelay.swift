import Foundation

/// The wait before the panel shows, without a clock: over on the next main queue turn, or, while isHeld, when the test ends it.
final class SwitcherFakeDelay {
    var isHeld = false
    private var heldWork: [() -> Void] = []

    func run(after delay: TimeInterval, _ work: @escaping () -> Void) {
        if isHeld {
            heldWork.append(work)
            return
        }

        DispatchQueue.main.async(execute: work)
    }

    /// Runs the work held the longest.
    func end() {
        let work = heldWork.removeFirst()
        work()
    }
}

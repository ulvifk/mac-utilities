import Foundation

final class SystemWallClock: WallClock {
    func now() -> Date {
        return Date()
    }

    /// A wall deadline, unlike a plain one, keeps counting while the Mac sleeps, so a Mac that slept past the date performs the work on waking.
    /// A timer rather than asyncAfter, whose leeway grows with the delay, up to a minute.
    func schedule(_ work: DispatchWorkItem, at date: Date) {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: .now() + date.timeIntervalSinceNow, leeway: .seconds(1))
        timer.setEventHandler {
            work.perform()
            timer.cancel() // the handler keeps the timer alive until here
        }
        timer.resume()
    }
}

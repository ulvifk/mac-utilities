import Foundation
import Testing
@testable import MacUtilities

@MainActor
struct SystemWallClockTests {
    @Test
    func performsUncancelledWorkOnceTheDateIsReached() async throws {
        let clock = SystemWallClock()
        let date = clock.now().addingTimeInterval(0.05)
        var performedAt: [Date] = []
        var didPerformCancelledWork = false
        let cancelledWork = DispatchWorkItem { didPerformCancelledWork = true }

        clock.schedule(cancelledWork, at: date)
        clock.schedule(DispatchWorkItem { performedAt.append(clock.now()) }, at: date)
        cancelledWork.cancel()
        try await waitForOutsideEvent { !performedAt.isEmpty }
        await letMainQueueRun()

        #expect(performedAt.count == 1)
        #expect(performedAt[0] >= date, "The work ran before its date")
        #expect(!didPerformCancelledWork, "Cancelled work ran")
    }
}

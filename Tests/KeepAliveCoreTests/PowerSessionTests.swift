import XCTest
import Darwin
import IOKit.pwr_mgt
@testable import KeepAliveCore

private final class FakeDriver: AssertionDriver {
    var active: Set<UInt32> = []
    var released: [UInt32] = []
    var requested: [TimeInterval?] = []
    var rejectScreen = false
    private var id: UInt32 = 0

    func create(display: Bool, seconds: TimeInterval?) throws -> UInt32 {
        if display && rejectScreen { throw PowerError.denied }
        id += 1
        requested.append(seconds)
        active.insert(id)
        return id
    }

    func release(_ id: UInt32) {
        released.append(id)
        active.remove(id)
    }
}

final class PowerSessionTests: XCTestCase {
    let clock = ContinuousClock.now

    func testSelections() {
        XCTAssertEqual(DurationChoice.allCases.map(\.seconds), [900, 1800, 3600, 7200, 14400, nil])
    }

    func testDeadlineAndScreenSwitchDoNotExtendSession() throws {
        let driver = FakeDriver()
        let session = PowerSession(driver: driver)
        try session.start(seconds: 600, display: false, now: clock)
        try session.setDisplay(true, now: clock.advanced(by: .seconds(50)))
        XCTAssertEqual(driver.requested, [600, 550, 550])
        XCTAssertEqual(driver.active, [2, 3])
        XCTAssertTrue(session.keepsDisplay)
        XCTAssertFalse(session.expireIfNeeded(now: clock.advanced(by: .seconds(599))))
        XCTAssertTrue(session.expireIfNeeded(now: clock.advanced(by: .seconds(600))))
        XCTAssertTrue(driver.active.isEmpty)
        XCTAssertFalse(session.isActive)
        XCTAssertFalse(session.keepsDisplay)
    }

    func testMovingWallClockOnlyChangesDisplayedEndTime() throws {
        let driver = FakeDriver()
        let session = PowerSession(driver: driver)
        try session.start(seconds: 60, display: false, now: clock)
        let after = clock.advanced(by: .milliseconds(10_250))
        let original = Date(timeIntervalSince1970: 100_000)
        for adjustment in [-3600.0, 3600.0] {
            let changed = original.addingTimeInterval(adjustment)
            XCTAssertEqual(session.endForDisplay(now: after, wallTime: changed),
                           changed.addingTimeInterval(49.75))
        }
        try session.setDisplay(true, now: after)
        XCTAssertEqual(driver.requested, [60, 49.75, 49.75])
        XCTAssertEqual(session.deadline, clock.advanced(by: .seconds(60)))
        XCTAssertTrue(session.expireIfNeeded(now: clock.advanced(by: .seconds(60))))
        XCTAssertNil(session.endForDisplay())
    }

    func testReconfigurationFailureRetainsPreviousAssertion() throws {
        let driver = FakeDriver()
        let session = PowerSession(driver: driver)
        try session.start(seconds: 60, display: false, now: clock)
        driver.rejectScreen = true
        XCTAssertThrowsError(try session.setDisplay(true, now: clock))
        XCTAssertEqual(driver.active, [1])
        XCTAssertEqual(driver.released, [2])
        XCTAssertEqual(session.deadline, clock.advanced(by: .seconds(60)))
        XCTAssertFalse(session.keepsDisplay)
    }

    func testUnlimitedAndRepeatedStop() throws {
        let driver = FakeDriver()
        let session = PowerSession(driver: driver)
        try session.start(seconds: nil, display: true)
        XCTAssertFalse(session.expireIfNeeded(now: clock.advanced(by: .seconds(1_000_000))))
        XCTAssertEqual(driver.active.count, 2)
        session.stop()
        session.stop()
        XCTAssertTrue(driver.active.isEmpty)
        XCTAssertEqual(driver.released.count, 2)
    }

    func testInvalidDurationCannotAccidentallyStartUnlimited() {
        let driver = FakeDriver()
        let session = PowerSession(driver: driver)
        for timeout in [Double.nan, Double.infinity, .greatestFiniteMagnitude, .leastNonzeroMagnitude, -1.0, 0.0] {
            XCTAssertThrowsError(try session.start(seconds: timeout, display: true))
        }
        XCTAssertTrue(driver.active.isEmpty)
    }

    func testDestructionReleasesOnlyOwnedAssertions() throws {
        let driver = FakeDriver()
        let other = try driver.create(display: false, seconds: nil)
        var session: PowerSession? = PowerSession(driver: driver)
        try session?.start(seconds: nil, display: true)
        session = nil
        XCTAssertEqual(driver.active, [other])
    }

    func testCaffeinateRefusesUnrelatedProcess() {
        XCTAssertNil(Caffeinate.identify(getpid()))
        let fake = Caffeinate(id: getpid(), startSeconds: 1, startMicroseconds: 1, uid: getuid())
        XCTAssertThrowsError(try fake.stopAfterConfirmation())
    }

    func testIOKitStartAndStop() throws {
        let driver = SystemDriver()
        let id = try driver.create(display: false, seconds: 3)
        let properties = IOPMAssertionCopyProperties(id)?.takeRetainedValue() as? [String: Any]
        driver.release(id)
        XCTAssertEqual(properties?["AssertType"] as? String, kIOPMAssertionTypePreventUserIdleSystemSleep)
        XCTAssertEqual(properties?["AssertLevel"] as? Int, 255)
        XCTAssertNil(IOPMAssertionCopyProperties(id)?.takeRetainedValue())
    }
}

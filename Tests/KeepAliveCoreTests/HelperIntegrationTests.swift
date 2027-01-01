import XCTest
import Foundation
import Darwin
@testable import KeepAliveCore

final class HelperIntegrationTests: XCTestCase {
    func testRestrictedLookupShowsNoticeWithoutOfferingStop() {
        let active: [String: Any] = ["Process Name": "caffeinate", "AssertLevel": 255]
        let restricted = Caffeinate.discover([20: [active]]) { _ in nil }
        XCTAssertTrue(restricted.hasUnverifiedRequests)
        XCTAssertTrue(restricted.verified.isEmpty)

        let known = Caffeinate(id: 99, startSeconds: 10, startMicroseconds: 1, uid: getuid())
        let mixed = Caffeinate.discover([20: [active], 99: [active, active]]) { $0 == 99 ? known : nil }
        XCTAssertEqual(mixed.verified, [known])
        XCTAssertTrue(mixed.hasUnverifiedRequests)
    }

    func testNoActiveCaffeinateDoesNotShowNotice() {
        let discovery = Caffeinate.discover([
            30: [["Process Name": "caffeinate", "AssertLevel": 0]],
            40: [["Process Name": "Other", "AssertLevel": 255]]
        ]) { _ in XCTFail("Unexpected process lookup"); return nil }
        XCTAssertTrue(discovery.verified.isEmpty)
        XCTAssertFalse(discovery.hasUnverifiedRequests)
    }

    func testOwnTemporaryCaffeinateWithRevalidation() throws {
        // The test creates a short-lived child and never selects an existing helper.
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        child.arguments = ["-i", "-t", "6"]
        try child.run()
        defer {
            if child.isRunning { child.terminate() }
            child.waitUntilExit()
        }
        var observed: Caffeinate?
        for _ in 0..<60 {
            guard child.isRunning else { break }
            observed = try Caffeinate.running().verified.first { $0.id == child.processIdentifier }
            if observed != nil { break }
            Thread.sleep(forTimeInterval: 0.025)
        }
        guard let helper = observed else {
            throw XCTSkip("O ambiente não expõe os pedidos de energia do processo de teste.")
        }
        let stale = Caffeinate(id: helper.id, startSeconds: helper.startSeconds + 1,
                               startMicroseconds: helper.startMicroseconds, uid: helper.uid)
        XCTAssertThrowsError(try stale.stopAfterConfirmation())
        guard child.isRunning, child.processIdentifier == helper.id else {
            XCTFail("O processo de teste terminou antes da confirmação.")
            return
        }
        try helper.stopAfterConfirmation()
        child.waitUntilExit()
        XCTAssertThrowsError(try helper.stopAfterConfirmation())
    }
}

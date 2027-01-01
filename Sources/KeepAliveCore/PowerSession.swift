import Foundation
import IOKit.pwr_mgt

public enum DurationChoice: Int, CaseIterable, Identifiable {
    case quarter = 15
    case half = 30
    case hour = 60
    case twoHours = 120
    case fourHours = 240
    case unlimited = 0

    public var id: Int { rawValue }
    public var seconds: TimeInterval? { self == .unlimited ? nil : TimeInterval(rawValue * 60) }
    public var title: String {
        switch self {
        case .unlimited: return "Sem limite"
        case .hour: return "1 hora"
        case .twoHours, .fourHours: return "\(rawValue / 60) horas"
        default: return "\(rawValue) minutos"
        }
    }
}

public enum PowerError: LocalizedError {
    case denied
    case invalidDuration

    public var errorDescription: String? {
        switch self {
        case .denied: return "O macOS recusou o pedido de energia."
        case .invalidDuration: return "Escolha um prazo válido."
        }
    }
}

protocol AssertionDriver {
    func create(display: Bool, seconds: TimeInterval?) throws -> UInt32
    func release(_ id: UInt32)
}

struct SystemDriver: AssertionDriver {
    func create(display: Bool, seconds: TimeInterval?) throws -> UInt32 {
        var id = IOPMAssertionID(0)
        let kind = display ? kIOPMAssertionTypePreventUserIdleDisplaySleep
                           : kIOPMAssertionTypePreventUserIdleSystemSleep
        let reason = display ? "Mac KeepAlive • Tela" : "Mac KeepAlive • Sistema"
        // IOKit turns off timed assertions even when the UI thread is busy.
        let result = IOPMAssertionCreateWithDescription(
            kind as CFString, reason as CFString, nil, nil, nil, seconds ?? 0, nil, &id
        )
        guard result == kIOReturnSuccess else { throw PowerError.denied }
        return id
    }

    func release(_ id: UInt32) { IOPMAssertionRelease(id) }
}

/// Confine to one thread. The app owns only the identifiers in this session.
public final class PowerSession {
    private let driver: AssertionDriver
    private var ids: [UInt32] = []
    public private(set) var deadline: ContinuousClock.Instant?
    public private(set) var keepsDisplay = false
    public var isActive: Bool { !ids.isEmpty }

    public convenience init() { self.init(driver: SystemDriver()) }
    init(driver: AssertionDriver) { self.driver = driver }

    public func start(seconds: TimeInterval?, display: Bool, now: ContinuousClock.Instant = .now) throws {
        if let seconds, !seconds.isFinite || seconds <= 0 || seconds >= Double(Int64.max / 2) {
            throw PowerError.invalidDuration
        }
        let end = seconds.map { now.advanced(by: .seconds($0)) }
        if let end, end <= now { throw PowerError.invalidDuration }
        try replace(display: display, seconds: seconds, end: end)
    }

    private func replace(display: Bool, seconds: TimeInterval?, end: ContinuousClock.Instant?) throws {
        var acquired = [try driver.create(display: false, seconds: seconds)]
        if display {
            do { acquired.append(try driver.create(display: true, seconds: seconds)) }
            catch {
                acquired.forEach(driver.release)
                throw error
            }
        }
        // Do not interrupt a running task if acquiring the replacement fails.
        ids.forEach(driver.release)
        ids = acquired
        deadline = end
        keepsDisplay = display
    }

    private func remaining(at now: ContinuousClock.Instant) -> TimeInterval? {
        guard let deadline else { return nil }
        let parts = now.duration(to: deadline).components
        return max(0, Double(parts.seconds) + Double(parts.attoseconds) / 1e18)
    }

    // Wall time is for the menu only. Changing it must never change the actual deadline.
    public func endForDisplay(now: ContinuousClock.Instant = .now, wallTime: Date = .now) -> Date? {
        remaining(at: now).map { wallTime.addingTimeInterval($0) }
    }

    public func setDisplay(_ display: Bool, now: ContinuousClock.Instant = .now) throws {
        expireIfNeeded(now: now)
        guard isActive, display != keepsDisplay else { return }
        try replace(display: display, seconds: remaining(at: now), end: deadline)
    }

    @discardableResult
    public func expireIfNeeded(now: ContinuousClock.Instant = .now) -> Bool {
        guard let deadline, deadline <= now else { return false }
        stop()
        return true
    }

    public func stop() {
        ids.forEach(driver.release)
        ids.removeAll()
        deadline = nil
        keepsDisplay = false
    }

    deinit { stop() }
}

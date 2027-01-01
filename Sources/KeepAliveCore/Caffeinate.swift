import Foundation
import Darwin
import IOKit.pwr_mgt

public enum HelperFailure: LocalizedError {
    case unavailable, changed, denied

    public var errorDescription: String? {
        switch self {
        case .unavailable: return "Não foi possível consultar os pedidos externos."
        case .changed: return "O processo mudou ou terminou. A lista foi atualizada."
        case .denied: return "O macOS recusou o encerramento do caffeinate."
        }
    }
}

/// Identity taken when displaying the list and checked again after confirmation.
public struct Caffeinate: Equatable, Identifiable {
    public let id: Int32
    let startSeconds: UInt64
    let startMicroseconds: UInt64
    let uid: UInt32

    public var since: Date { Date(timeIntervalSince1970: Double(startSeconds)) }

    static func identify(_ pid: Int32) -> Caffeinate? {
        guard pid > 1 else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_pid == UInt32(pid), info.pbi_uid == getuid(),
              info.pbi_ruid == getuid(), info.pbi_start_tvsec != 0 else { return nil }
        var path = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &path, UInt32(path.count)) > 0,
              String(cString: path) == "/usr/bin/caffeinate" else { return nil }
        return Caffeinate(id: pid, startSeconds: info.pbi_start_tvsec,
                          startMicroseconds: info.pbi_start_tvusec, uid: info.pbi_uid)
    }

    public struct Discovery {
        public let verified: [Caffeinate]
        public let hasUnverifiedRequests: Bool
    }

    public static func running() throws -> Discovery {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let result = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else {
            throw HelperFailure.unavailable
        }
        return discover(result, identify: identify)
    }

    static func discover(_ requests: [NSNumber: [[String: Any]]],
                         identify: (Int32) -> Caffeinate?) -> Discovery {
        var verified: [Caffeinate] = []
        var unverified = false
        for (key, values) in requests {
            guard values.contains(where: {
                $0["Process Name"] as? String == "caffeinate"
                    && ($0["AssertLevel"] as? Int ?? 0) > 0
            }) else { continue }
            // A name from IOKit is enough to show a notice, never a stop button.
            if let helper = identify(key.int32Value) {
                verified.append(helper)
            } else {
                unverified = true
            }
        }
        return Discovery(verified: verified.sorted { $0.id < $1.id },
                         hasUnverifiedRequests: unverified)
    }

    /// Must only be called from the explicit per-process confirmation action.
    public func stopAfterConfirmation() throws {
        guard try Self.running().verified.contains(self), Self.identify(id) == self else {
            throw HelperFailure.changed
        }
        guard Darwin.kill(id, SIGTERM) == 0 else { throw HelperFailure.denied }
    }
}

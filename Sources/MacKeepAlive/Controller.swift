import AppKit
import SwiftUI
import ServiceManagement
import KeepAliveCore

@MainActor
final class Controller: NSObject, ObservableObject {
    private let session = PowerSession()
    private var expiry: Task<Void, Never>?
    private let prefs = UserDefaults.standard
    @Published private(set) var active = false
    @Published private(set) var duration: DurationChoice = .hour
    @Published private(set) var display = false
    @Published private(set) var helpers: [Caffeinate] = []
    @Published private(set) var hasUnverifiedRequests = false
    @Published private(set) var helperUnavailable = false
    @Published private(set) var startAtLogin = false
    @Published private(set) var loginNeedsApproval = false
    @Published var problem: String?
    var changed: (() -> Void)?

    override init() {
        super.init()
        if let mins = prefs.object(forKey: "minutes") as? Int {
            duration = DurationChoice(rawValue: mins) ?? .hour
        }
        display = prefs.bool(forKey: "display")
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(refresh), name: NSWorkspace.didWakeNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(refresh), name: NSNotification.Name.NSSystemClockDidChange, object: nil
        )
    }

    var summary: String {
        if !active { return "Repouso normal" }
        guard let deadline = session.endForDisplay() else { return "Sem limite de tempo" }
        return "Até " + deadline.formatted(date: .omitted, time: .shortened)
    }

    @objc func refresh() {
        if session.expireIfNeeded() { sync() }
        else if session.deadline != nil { changed?() }
        updateLogin()
        do {
            let discovery = try Caffeinate.running()
            helpers = discovery.verified
            hasUnverifiedRequests = discovery.hasUnverifiedRequests
            helperUnavailable = false
        } catch {
            helpers = []
            hasUnverifiedRequests = false
            helperUnavailable = true
        }
    }

    private func sync() {
        expiry?.cancel()
        expiry = nil
        active = session.isActive
        if let deadline = session.deadline {
            expiry = Task { @MainActor [weak self] in
                do { try await ContinuousClock().sleep(until: deadline) }
                catch { return }
                guard let self, !Task.isCancelled else { return }
                self.session.expireIfNeeded()
                self.sync()
            }
        }
        changed?()
    }

    func toggle() {
        problem = nil
        if session.isActive {
            session.stop()
        } else {
            do { try session.start(seconds: duration.seconds, display: display) }
            catch { problem = error.localizedDescription }
        }
        sync()
    }

    func choose(_ value: DurationChoice) {
        problem = nil
        guard value != duration else { return }
        do {
            if session.isActive { try session.start(seconds: value.seconds, display: display) }
            duration = value
            prefs.set(value.rawValue, forKey: "minutes")
            sync()
        } catch { problem = error.localizedDescription }
    }

    func setDisplay(_ value: Bool) {
        problem = nil
        do {
            try session.setDisplay(value)
            display = value
            prefs.set(value, forKey: "display")
            sync()
        } catch { problem = error.localizedDescription }
    }

    func shutdown() {
        expiry?.cancel()
        session.stop()
    }

    private func updateLogin() {
        let status = SMAppService.mainApp.status
        startAtLogin = status == .enabled || status == .requiresApproval
        loginNeedsApproval = status == .requiresApproval
    }

    func setLogin(_ value: Bool) {
        problem = nil
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            problem = "Não foi possível alterar o início automático. Abra o app pela pasta Aplicativos e tente novamente."
        }
        updateLogin()
    }

    func confirmStop(_ helper: Caffeinate) {
        problem = nil
        let alert = NSAlert()
        alert.messageText = "Encerrar o caffeinate externo?"
        alert.informativeText = "O processo \(helper.id) está ativo desde \(helper.since.formatted(date: .abbreviated, time: .shortened)). A tarefa associada pode perder a proteção contra repouso. Outros pedidos continuarão como estão."
        alert.addButton(withTitle: "Cancelar")
        alert.addButton(withTitle: "Encerrar este processo").hasDestructiveAction = true
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        do { try helper.stopAfterConfirmation() }
        catch { problem = error.localizedDescription }
        refresh()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            self?.refresh()
        }
    }
}

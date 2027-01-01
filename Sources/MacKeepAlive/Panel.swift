import SwiftUI
import ServiceManagement
import KeepAliveCore

struct Panel: View {
    @ObservedObject var model: Controller

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 39, height: 39).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mac KeepAlive").font(.headline)
                    Text(model.active ? model.summary : "Sessão desligada")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Manter acordado", isOn: Binding(get: { model.active }, set: { _ in model.toggle() }))
                    .toggleStyle(.switch).labelsHidden().accessibilityLabel("Manter o Mac acordado")
            }
            Divider()
            HStack {
                Label("Duração", systemImage: "timer")
                Spacer()
                Picker("Duração", selection: Binding(get: { model.duration }, set: model.choose)) {
                    ForEach(DurationChoice.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }.labelsHidden().frame(width: 124)
            }
            Toggle(isOn: Binding(get: { model.display }, set: model.setDisplay)) {
                Label("Manter a tela ligada", systemImage: "display")
            }.toggleStyle(.switch).controlSize(.small)
            if !model.helpers.isEmpty || model.hasUnverifiedRequests {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Caffeinate externo").font(.subheadline.bold())
                    Text("O interruptor acima controla só este app.").font(.caption).foregroundStyle(.secondary)
                    if model.hasUnverifiedRequests {
                        Text("Há um pedido de caffeinate que o app não conseguiu verificar. Confira no Monitor de Atividade.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    if model.helpers.count <= 3 {
                        ForEach(model.helpers) { helper in row(helper) }
                    } else {
                        ScrollView {
                            VStack(spacing: 6) { ForEach(model.helpers) { helper in row(helper) } }
                        }.frame(height: 96)
                    }
                }
            } else if model.helperUnavailable {
                Text("Não foi possível verificar pedidos externos.").font(.caption).foregroundStyle(.secondary)
            }
            if let problem = model.problem {
                Text(problem).foregroundStyle(.orange).font(.caption).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                Toggle("Abrir ao iniciar sessão", isOn: Binding(get: { model.startAtLogin }, set: model.setLogin))
                    .toggleStyle(.checkbox).font(.caption)
                Spacer()
                Button("Sair") { NSApp.terminate(nil) }.buttonStyle(.plain)
                    .font(.caption).foregroundStyle(.secondary).keyboardShortcut("q")
            }
            if model.loginNeedsApproval {
                Button("Autorizar nos Ajustes do Sistema") { SMAppService.openSystemSettingsLoginItems() }
                    .font(.caption).buttonStyle(.link)
            }
        }
        .padding(16).frame(width: 308).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ helper: Caffeinate) -> some View {
        HStack {
            Text("PID \(String(helper.id))").monospacedDigit()
            Text(helper.since, style: .relative).foregroundStyle(.secondary)
            Spacer()
            Button("Encerrar…") { model.confirmStop(helper) }.controlSize(.small)
        }.font(.caption)
    }
}

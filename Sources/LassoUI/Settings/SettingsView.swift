import AppKit
import LassoLLM
import LassoSettings
import SwiftUI

public struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    var onRecordingChange: (Bool) -> Void
    var hotkeyError: String?
    var onClearHistory: (() -> Void)?
    @State private var confirmClear = false

    public init(settings: SettingsStore, hotkeyError: String? = nil,
                onClearHistory: (() -> Void)? = nil, onRecordingChange: @escaping (Bool) -> Void) {
        self.settings = settings
        self.hotkeyError = hotkeyError
        self.onClearHistory = onClearHistory
        self.onRecordingChange = onRecordingChange
    }

    public var body: some View {
        Form {
            if settings.environment.isDemo {
                Section {
                    Label("Modo demo: las claves y ajustes solo viven en memoria y las respuestas son simuladas.", systemImage: "testtube.2")
                        .foregroundStyle(.secondary)
                }
            }

            Section("General") {
                LabeledContent("Atajo de captura") {
                    ShortcutRecorder(combo: $settings.hotkey, onRecordingChange: onRecordingChange)
                }
                if let hotkeyError {
                    Text(hotkeyError).font(.caption).foregroundStyle(.red)
                }
                Picker("Modelo por defecto", selection: $settings.defaultModelID) {
                    ForEach(Provider.allCases) { provider in
                        Section(provider.displayName) {
                            ForEach(ModelCatalog.models(for: provider)) { option in
                                Text(option.displayName).tag(option.id)
                            }
                        }
                    }
                }
                Picker("Idioma de respuesta", selection: $settings.responseLanguage) {
                    ForEach(ResponseLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
            }

            Section {
                ForEach(Provider.allCases) { provider in
                    APIKeyRow(provider: provider, settings: settings)
                }
            } header: {
                Text("API keys")
            } footer: {
                Text(settings.environment.isDemo
                     ? "En demo no se guardan en el Llavero."
                     : "Se guardan en el Llavero de macOS y solo se envían al proveedor correspondiente.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Guardar historial de capturas", isOn: $settings.saveHistory)
                if let onClearHistory {
                    Button("Borrar historial…", role: .destructive) { confirmClear = true }
                        .confirmationDialog("¿Borrar todo el historial?", isPresented: $confirmClear) {
                            Button("Borrar todo", role: .destructive, action: onClearHistory)
                        } message: {
                            Text("Se eliminarán las capturas y conversaciones guardadas. No se puede deshacer.")
                        }
                }
            } header: {
                Text("Historial")
            } footer: {
                Text(settings.environment.isDemo
                     ? "En demo el historial solo vive en memoria."
                     : "Las capturas y conversaciones se guardan solo en este Mac (últimas 100).")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct APIKeyRow: View {
    let provider: Provider
    @ObservedObject var settings: SettingsStore
    @State private var draft = ""
    @State private var error: String?

    var configured: Bool { settings.configuredProviders.contains(provider) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(provider.displayName).font(.headline)
                Spacer()
                Label(configured ? "Guardada" : "Sin configurar",
                      systemImage: configured ? "checkmark.seal.fill" : "key")
                    .font(.caption)
                    .foregroundStyle(configured ? .green : .secondary)
            }
            HStack {
                SecureField("API key de \(provider.displayName)", text: $draft,
                            prompt: Text(configured ? "Pega otra para reemplazarla" : "Pega tu API key"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(save)
                Button("Guardar", action: save).disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                if configured {
                    Button("Borrar", role: .destructive) { store(nil) }
                }
            }
            HStack {
                Link("Conseguir una key", destination: provider.keysURL).font(.caption)
                if let error { Text(error).font(.caption).foregroundStyle(.red) }
            }
        }
        .padding(.vertical, 2)
    }

    private func save() { store(draft) }

    private func store(_ value: String?) {
        do {
            try settings.setAPIKey(value, for: provider)
            draft = ""
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

import LassoLLM
import LassoSettings
import SwiftUI

struct ChatView: View {
    @ObservedObject var model: ChatViewModel
    @ObservedObject var settings: SettingsStore
    var onOpenSettings: () -> Void
    var onClose: () -> Void
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            conversation
            Divider()
            composer
        }
        .frame(minWidth: 360, minHeight: 380)
        .background(.regularMaterial)
        .onAppear { inputFocused = true }
    }

    // MARK: Header: thumbnail + model picker

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(nsImage: model.image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: 120, maxHeight: 80)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
                .help("Solo esta imagen se envía al modelo")

            VStack(alignment: .leading, spacing: 6) {
                modelMenu
                if settings.environment.isDemo {
                    Label("Demo: respuestas simuladas", systemImage: "testtube.2")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button(action: onClose) { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .help("Cerrar (Esc)")
        }
        .padding(12)
        .padding(.top, 14) // room for the hidden title bar
    }

    private var modelMenu: some View {
        Menu {
            ForEach(Provider.allCases) { provider in
                Section(provider.displayName) {
                    ForEach(ModelCatalog.models(for: provider)) { option in
                        Button {
                            model.modelID = option.id
                        } label: {
                            Text(option.displayName + (model.isAvailable(option) ? "" : "  · sin API key"))
                        }
                    }
                }
            }
            Divider()
            Button("Ajustes…", action: onOpenSettings)
        } label: {
            Text(model.model.displayName)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(model.isStreaming)
    }

    // MARK: Conversation

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if model.messages.isEmpty {
                        Text("Pregunta lo que quieras sobre la captura.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 24)
                    }
                    ForEach(model.messages) { message in
                        bubble(message).id(message.id)
                    }
                    if let error = model.errorMessage {
                        errorView(error)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(12)
            }
            .onChange(of: model.messages.last?.text) { _, _ in
                proxy.scrollTo("bottom", anchor: .bottom)
            }
        }
    }

    @ViewBuilder
    private func bubble(_ message: ChatMessage) -> some View {
        switch message.role {
        case .user:
            HStack {
                Spacer(minLength: 40)
                Text(message.text)
                    .textSelection(.enabled)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.18)))
            }
        case .assistant:
            if message.text.isEmpty && model.isStreaming {
                ProgressView().controlSize(.small)
            } else {
                MarkdownView(text: message.text)
            }
        }
    }

    private func errorView(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text(error).fixedSize(horizontal: false, vertical: true)
                Button("Abrir Ajustes", action: onOpenSettings).buttonStyle(.link)
            }
        }
        .font(.callout)
    }

    // MARK: Composer

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Pregunta sobre la imagen…", text: $model.input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...5)
                .focused($inputFocused)
                .onSubmit { model.send() }
                .disabled(model.isStreaming)
            if model.isStreaming {
                Button(action: model.stop) { Image(systemName: "stop.circle.fill").font(.title2) }
                    .buttonStyle(.borderless)
                    .help("Detener")
            } else {
                Button(action: model.send) { Image(systemName: "arrow.up.circle.fill").font(.title2) }
                    .buttonStyle(.borderless)
                    .disabled(!model.canSend)
                    .keyboardShortcut(.return, modifiers: [])
                    .help("Enviar (↩)")
            }
        }
        .padding(12)
        .onChange(of: model.isStreaming) { _, streaming in
            if !streaming { inputFocused = true }
        }
    }
}

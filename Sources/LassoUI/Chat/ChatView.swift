import LassoLLM
import LassoSettings
import SwiftUI

/// Glass chat: conversation on top, input bar at the bottom, and a slim
/// action row (new capture · history · continue in Claude/ChatGPT).
struct ChatView: View {
    @ObservedObject var model: ChatViewModel
    @ObservedObject var settings: SettingsStore
    var actions: ChatActions
    var onClose: () -> Void
    var onHeightChange: (CGFloat) -> Void = { _ in }

    @FocusState private var inputFocused: Bool
    @State private var conversationHeight: CGFloat = 0

    static let maxConversationHeight: CGFloat = 470

    private var expanded: Bool { !model.messages.isEmpty || model.errorMessage != nil }

    var body: some View {
        VStack(spacing: 0) {
            if expanded {
                conversation
                hairline
            }
            inputBar
            actionRow
        }
        .frame(width: ChatPanel.width)
        .glassEdge()
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { proxy in
            Color.clear.preference(key: PanelHeightKey.self, value: proxy.size.height)
        })
        .onPreferenceChange(PanelHeightKey.self) { onHeightChange($0) }
        .onAppear { inputFocused = true }
        .animation(.spring(duration: 0.25), value: expanded)
    }

    private var hairline: some View {
        Rectangle().fill(.white.opacity(0.08)).frame(height: 1)
    }

    // MARK: Conversation (above the input)

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(turns.enumerated()), id: \.offset) { index, turn in
                        if index > 0 { Rectangle().fill(.white.opacity(0.06)).frame(height: 1) }
                        turnView(turn)
                    }
                    if let error = model.errorMessage {
                        errorView(error)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 12)
                .background(GeometryReader { p in
                    Color.clear.preference(key: ConversationHeightKey.self, value: p.size.height)
                })
            }
            .frame(height: min(conversationHeight, Self.maxConversationHeight))
            .onPreferenceChange(ConversationHeightKey.self) { conversationHeight = $0 }
            .onChange(of: model.messages.last?.text) { _, _ in
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }

    private struct Turn {
        var question: ChatMessage
        var answer: ChatMessage?
    }

    private var turns: [Turn] {
        var result: [Turn] = []
        for message in model.messages {
            switch message.role {
            case .user: result.append(Turn(question: message))
            case .assistant: if !result.isEmpty { result[result.count - 1].answer = message }
            }
        }
        return result
    }

    private func turnView(_ turn: Turn) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(turn.question.text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .textSelection(.enabled)
            if let answer = turn.answer {
                if answer.text.isEmpty && model.isStreaming {
                    ThinkingDots()
                } else {
                    MarkdownView(text: answer.text)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
        }
    }

    private func errorView(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text(error).fixedSize(horizontal: false, vertical: true)
                Button("Abrir Ajustes", action: actions.openSettings).buttonStyle(.link)
            }
        }
        .font(.callout)
    }

    // MARK: Input bar (bottom)

    private var inputBar: some View {
        HStack(spacing: 12) {
            Image(nsImage: model.image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
                .help("Solo esta imagen se envía al modelo")

            TextField(model.messages.isEmpty ? "Pregunta sobre la selección…" : "Sigue preguntando…",
                      text: $model.input, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .lineLimit(1...4)
                .focused($inputFocused)
                .onSubmit { model.send() }
                .disabled(model.isStreaming)

            modelChip
            sendButton
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var modelChip: some View {
        Menu {
            ForEach(Provider.allCases) { provider in
                Section(provider.displayName) {
                    ForEach(ModelCatalog.models(for: provider)) { option in
                        Button {
                            model.modelID = option.id
                        } label: {
                            if option.id == model.modelID {
                                Label(option.displayName, systemImage: "checkmark")
                            } else {
                                Text(option.displayName + (model.isAvailable(option) ? "" : "  · sin API key"))
                            }
                        }
                    }
                }
            }
            Divider()
            Button("Ajustes…", action: actions.openSettings)
        } label: {
            chipLabel
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(.white.opacity(0.10)))
                .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(model.isStreaming)
        .help("Modelo")
    }

    private var chipLabel: Text {
        let name = Text(model.model.displayName.replacingOccurrences(of: "Claude ", with: ""))
            .font(.system(size: 12, weight: .medium))
        guard settings.environment.isDemo else { return name }
        return Text("DEMO  ").font(.system(size: 9, weight: .bold)).foregroundColor(.orange) + name
    }

    @ViewBuilder
    private var sendButton: some View {
        if model.isStreaming {
            Button(action: model.stop) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(.white.opacity(0.15)))
            }
            .buttonStyle(.plain)
            .help("Detener")
        } else {
            Button(action: model.send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(model.canSend ? .black : .white.opacity(0.5))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(model.canSend ? Color.white : Color.white.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .disabled(!model.canSend)
            .help("Enviar (↩)")
        }
    }

    // MARK: Action row

    private var actionRow: some View {
        HStack(spacing: 4) {
            ActionButton(symbol: "viewfinder", title: "Nueva captura", action: actions.newCapture)
            ActionButton(symbol: "clock.arrow.circlepath", title: "Historial", action: actions.showHistory)
            Spacer(minLength: 8)
            if let notice = model.notice {
                Text(notice)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                    .transition(.opacity)
            } else {
                ActionButton(symbol: "arrow.up.forward.app",
                             title: "Continuar en \(Handoff.appName(for: model.model.provider))") {
                    let message = Handoff.continueConversation(provider: model.model.provider,
                                                               messages: model.messages, imagePNG: model.imagePNG)
                    model.showNotice(message)
                }
                .disabled(!model.hasAnswer || model.isStreaming)
                .opacity(model.hasAnswer ? 1 : 0.4)
                .help("Abre la conversación en la app con la captura en el portapapeles")
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .animation(.easeInOut(duration: 0.2), value: model.notice)
    }
}

/// Small borderless icon + label button with a hover highlight.
struct ActionButton: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .medium))
                Text(title).font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(.white.opacity(hovering ? 0.95 : 0.6))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Capsule().fill(.white.opacity(hovering ? 0.10 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Three softly pulsing dots while the first tokens arrive.
private struct ThinkingDots: View {
    @State private var phase = false

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { i in
                Circle()
                    .fill(.white.opacity(0.7))
                    .frame(width: 6, height: 6)
                    .opacity(phase ? 1 : 0.25)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(i) * 0.2), value: phase)
            }
        }
        .padding(.vertical, 4)
        .onAppear { phase = true }
    }
}

private struct PanelHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct ConversationHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

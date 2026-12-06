import AppKit
import Foundation
import LassoHistory
import SwiftUI

/// History list shown inside the chat panel; picking a capture reopens its
/// conversation there.
struct HistoryView: View {
    @ObservedObject var history: HistoryStore
    var currentID: UUID?
    var onOpen: (CaptureSession) -> Void
    /// Back to the chat; `nil` when there is no chat to go back to.
    var onBack: (() -> Void)?
    var onClose: () -> Void
    @State private var confirmClear = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if let onBack {
                    Button(action: onBack) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                            Text("Chat").font(.system(size: 13, weight: .medium))
                        }
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.08)))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("[", modifiers: .command)
                    .help("Volver al chat (⌘[)")
                }
                Text("Historial").font(.system(size: 15, weight: .semibold))
                Spacer()
                if !history.sessions.isEmpty {
                    ActionButton(symbol: "trash", title: "Borrar todo") { confirmClear = true }
                }
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Cerrar (Esc)")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Rectangle().fill(.white.opacity(0.08)).frame(height: 1)

            if history.sessions.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock").font(.system(size: 28)).foregroundStyle(.white.opacity(0.35))
                    Text("Aún no hay capturas").foregroundStyle(.white.opacity(0.6))
                    Text("Las conversaciones aparecerán aquí después de la primera respuesta.")
                        .font(.caption).foregroundStyle(.white.opacity(0.4))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(30)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(history.sessions) { session in
                            HistoryRow(session: session, history: history, isCurrent: session.id == currentID) {
                                if session.id == currentID, let onBack { onBack() } else { onOpen(session) }
                            }
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .confirmationDialog("¿Borrar todo el historial?", isPresented: $confirmClear) {
            Button("Borrar todo", role: .destructive) { history.deleteAll() }
        } message: {
            Text("Se eliminarán las capturas y conversaciones guardadas. No se puede deshacer.")
        }
    }
}

private struct HistoryRow: View {
    let session: CaptureSession
    @ObservedObject var history: HistoryStore
    var isCurrent = false
    var onOpen: () -> Void
    @State private var hovering = false
    @State private var thumbnail: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let thumbnail {
                    Image(nsImage: thumbnail).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
                } else {
                    Color.white.opacity(0.08)
                }
            }
            .frame(width: 54, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.15), lineWidth: 0.5))

            VStack(alignment: .leading, spacing: 3) {
                Text(session.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                Text(session.preview)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            if hovering {
                Button {
                    history.delete(session.id)
                } label: {
                    Image(systemName: "trash").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
                .help("Borrar")
            } else {
                Text(session.updatedAt, format: .relative(presentation: .named))
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(hovering ? 0.08 : isCurrent ? 0.05 : 0)))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(perform: onOpen)
        .task(id: session.id) {
            if let data = history.imagePNG(for: session.id) { thumbnail = NSImage(data: data) }
        }
    }
}

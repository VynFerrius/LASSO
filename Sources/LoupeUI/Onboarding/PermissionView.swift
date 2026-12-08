import SwiftUI

/// Explains why Loupe needs Screen Recording before macOS asks.
public struct PermissionView: View {
    var alreadyAsked: Bool
    var onContinue: () -> Void
    var onOpenSettings: () -> Void
    var onCancel: () -> Void

    public init(alreadyAsked: Bool, onContinue: @escaping () -> Void, onOpenSettings: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.alreadyAsked = alreadyAsked
        self.onContinue = onContinue
        self.onOpenSettings = onOpenSettings
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(nsImage: LogoArtwork.menuBarImage(pointSize: 40))
                    .renderingMode(.template)
                    .foregroundStyle(.primary)
                Text("Loupe necesita permiso para ver la pantalla")
                    .font(.title3.weight(.semibold))
            }

            VStack(alignment: .leading, spacing: 8) {
                point("rectangle.dashed", "Solo captura la región que tú seleccionas, en el momento en que la seleccionas.")
                point("video.slash", "No graba vídeo. El historial queda solo en este Mac y puedes desactivarlo.")
                point("paperplane", "La imagen recortada se envía únicamente al modelo que elijas, y solo cuando preguntas.")
            }

            Text(alreadyAsked
                 ? "Activa Loupe en Ajustes del Sistema › Privacidad y seguridad › Grabación de pantalla. macOS puede pedirte reabrir la app."
                 : "Al continuar, macOS te mostrará su aviso. Si no aparece, actívalo en Ajustes del Sistema › Privacidad y seguridad › Grabación de pantalla.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Ahora no", action: onCancel).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Abrir Ajustes del Sistema", action: onOpenSettings)
                if !alreadyAsked {
                    Button("Continuar", action: onContinue).keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).frame(width: 18).foregroundStyle(.secondary)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

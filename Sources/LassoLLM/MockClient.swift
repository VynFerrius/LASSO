import Foundation

/// Demo-mode model: streams a canned Markdown answer word by word.
/// No network, no API key, no cost.
public struct MockClient: LLMClient {
    let delay: Duration

    public init(delay: Duration = .milliseconds(28)) {
        self.delay = delay
    }

    public func stream(_ request: ChatRequest) -> AsyncThrowingStream<String, Error> {
        let text = Self.answer(for: request)
        return AsyncThrowingStream { continuation in
            let task = Task {
                var first = true
                for word in text.split(separator: " ", omittingEmptySubsequences: false) {
                    if Task.isCancelled { break }
                    continuation.yield((first ? "" : " ") + word)
                    first = false
                    try? await Task.sleep(for: delay)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public static func answer(for request: ChatRequest) -> String {
        let question = request.messages.last { $0.role == .user }?.text ?? ""
        let turn = request.messages.filter { $0.role == .user }.count
        if turn > 1 {
            return """
            Siguiendo con la misma captura (respuesta simulada, turno \(turn)):

            - Has preguntado: *\(question)*
            - **T4** sigue siendo el valor más alto, casi el doble que **T3**.
            - La conversación mantiene la imagen original; no se ha capturado nada nuevo.
            """
        }
        return """
        ### Respuesta de demostración

        Estás en **LASSO Demo**: esta respuesta la genera un modelo simulado, sin red ni coste. Has preguntado: *\(question)*

        En la imagen se ve un gráfico de barras **"Ventas por trimestre"**:

        1. **T1** – nivel medio
        2. **T2** – sube respecto a T1
        3. **T3** – el más bajo
        4. **T4** – el más alto, destacado en oscuro

        > Con una API key real, \(request.model.displayName) recibiría solo esta imagen recortada y tu pregunta.

        Ejemplo de código: `let total = ventas.reduce(0, +)`

        ```swift
        let mejor = ventas.max()
        ```
        """
    }
}

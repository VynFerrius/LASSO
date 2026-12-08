import Foundation

/// Describes how the app is running. In demo mode Loupe never touches the
/// Keychain, never calls a real API and never asks for Screen Recording.
public struct AppEnvironment: Equatable, Sendable {
    public let isDemo: Bool

    public init(isDemo: Bool) {
        self.isDemo = isDemo
    }

    /// Demo mode is enabled by the `LoupeDemoMode` Info.plist key (set by
    /// `scripts/build-app.sh --demo`), the `LOUPE_DEMO=1` environment
    /// variable or the `--demo` launch argument.
    public static func resolve(
        info: [String: Any]?,
        environment: [String: String],
        arguments: [String]
    ) -> AppEnvironment {
        let fromInfo = (info?["LoupeDemoMode"] as? Bool) ?? false
        let fromEnv = environment["LOUPE_DEMO"] == "1"
        let fromArgs = arguments.contains("--demo")
        return AppEnvironment(isDemo: fromInfo || fromEnv || fromArgs)
    }

    public static let current = resolve(
        info: Bundle.main.infoDictionary,
        environment: ProcessInfo.processInfo.environment,
        arguments: CommandLine.arguments
    )

    /// Name shown in the UI.
    public var displayName: String { isDemo ? "Loupe Demo" : "Loupe" }
}

import Testing
@testable import LoupeSettings

@Suite struct AppEnvironmentTests {
    @Test func defaultsToNormalMode() {
        let env = AppEnvironment.resolve(info: [:], environment: [:], arguments: ["Loupe"])
        #expect(env.isDemo == false)
        #expect(env.displayName == "Loupe")
    }

    @Test func infoPlistEnablesDemo() {
        let env = AppEnvironment.resolve(info: ["LoupeDemoMode": true], environment: [:], arguments: [])
        #expect(env.isDemo)
        #expect(env.displayName == "Loupe Demo")
    }

    @Test func environmentVariableEnablesDemo() {
        #expect(AppEnvironment.resolve(info: nil, environment: ["LOUPE_DEMO": "1"], arguments: []).isDemo)
        #expect(!AppEnvironment.resolve(info: nil, environment: ["LOUPE_DEMO": "0"], arguments: []).isDemo)
    }

    @Test func launchArgumentEnablesDemo() {
        #expect(AppEnvironment.resolve(info: nil, environment: [:], arguments: ["Loupe", "--demo"]).isDemo)
    }
}

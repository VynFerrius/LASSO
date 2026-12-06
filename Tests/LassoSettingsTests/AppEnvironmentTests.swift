import Testing
@testable import LassoSettings

@Suite struct AppEnvironmentTests {
    @Test func defaultsToNormalMode() {
        let env = AppEnvironment.resolve(info: [:], environment: [:], arguments: ["LASSO"])
        #expect(env.isDemo == false)
        #expect(env.displayName == "LASSO")
    }

    @Test func infoPlistEnablesDemo() {
        let env = AppEnvironment.resolve(info: ["LassoDemoMode": true], environment: [:], arguments: [])
        #expect(env.isDemo)
        #expect(env.displayName == "LASSO Demo")
    }

    @Test func environmentVariableEnablesDemo() {
        #expect(AppEnvironment.resolve(info: nil, environment: ["LASSO_DEMO": "1"], arguments: []).isDemo)
        #expect(!AppEnvironment.resolve(info: nil, environment: ["LASSO_DEMO": "0"], arguments: []).isDemo)
    }

    @Test func launchArgumentEnablesDemo() {
        #expect(AppEnvironment.resolve(info: nil, environment: [:], arguments: ["LASSO", "--demo"]).isDemo)
    }
}

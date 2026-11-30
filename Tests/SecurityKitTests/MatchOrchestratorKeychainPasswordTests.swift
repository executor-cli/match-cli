import Testing
@testable import SecurityKit

struct MatchOrchestratorKeychainPasswordTests {
    private static func parameters(keychainPassword: String?) -> OrchestratorMatchParameters {
        OrchestratorMatchParameters(keychain: nil, keychainPassword: keychainPassword, p12Password: nil)
    }

    @Test
    func `given only key password when resolve then key password is returned`() throws {
        let password = try MatchOrchestratorDefault.resolveKeychainPassword(
            keychainArgs: Self.parameters(keychainPassword: nil),
            environment: ["KEY_PASSWORD": "machine"]
        )

        #expect(password == "machine")
    }

    @Test
    func `given keychain and key password when resolve then keychain password wins`() throws {
        let password = try MatchOrchestratorDefault.resolveKeychainPassword(
            keychainArgs: Self.parameters(keychainPassword: nil),
            environment: ["KEYCHAIN_PASSWORD": "keychain", "KEY_PASSWORD": "machine"]
        )

        #expect(password == "keychain")
    }

    @Test
    func `given flag and both variables when resolve then flag wins`() throws {
        let password = try MatchOrchestratorDefault.resolveKeychainPassword(
            keychainArgs: Self.parameters(keychainPassword: "flag"),
            environment: ["KEYCHAIN_PASSWORD": "keychain", "KEY_PASSWORD": "machine"]
        )

        #expect(password == "flag")
    }

    @Test
    func `given nothing set when resolve then it throws`() {
        #expect(throws: SecurityFailure.self) {
            try MatchOrchestratorDefault.resolveKeychainPassword(
                keychainArgs: Self.parameters(keychainPassword: nil),
                environment: [:]
            )
        }
    }
}

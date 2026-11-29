import Foundation
import Testing
@testable import SecurityKit

struct AppleAPICredentialsResolverTests {
    private static let samplePEM = """
    -----BEGIN PRIVATE KEY-----
    MIGTAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBHkwdwIBAQQg
    -----END PRIVATE KEY-----
    """

    private static var sampleBase64: String {
        Data(samplePEM.utf8).base64EncodedString()
    }

    @Test
    func `given gitlab env when resolve then base 64 key is decoded`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "gitlab-issuer",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "gitlab-key-id",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.sampleBase64,
            "APP_STORE_CONNECT_API_KEY_IS_KEY_CONTENT_BASE64": "true"
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(environment: env)

        // THEN
        #expect(credentials.issuerID == "gitlab-issuer")
        #expect(credentials.privateKeyID == "gitlab-key-id")
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given gitlab env without base 64 flag when resolve then defaults to decoding`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "issuer",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "key-id",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.sampleBase64
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(environment: env)

        // THEN
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given gitlab env with base 64 flag false when resolve then key is passed through`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "issuer",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "key-id",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.samplePEM,
            "APP_STORE_CONNECT_API_KEY_IS_KEY_CONTENT_BASE64": "false"
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(environment: env)

        // THEN
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given legacy env when resolve then pem passed through`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_ISSUER_ID": "legacy-issuer",
            "APP_STORE_CONNECT_KEY_ID": "legacy-key-id",
            "APP_STORE_CONNECT_PRIVATE_KEY": Self.samplePEM
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(environment: env)

        // THEN
        #expect(credentials.issuerID == "legacy-issuer")
        #expect(credentials.privateKeyID == "legacy-key-id")
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given pem override when resolve then returned as raw pem`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "gitlab",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "gitlab",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.sampleBase64
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(
            issuerIDOverride: "cli-issuer",
            privateKeyIDOverride: "cli-key-id",
            privateKeyOverride: Self.samplePEM,
            environment: env
        )

        // THEN
        #expect(credentials.issuerID == "cli-issuer")
        #expect(credentials.privateKeyID == "cli-key-id")
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given base 64 override when resolve then auto decoded to pem`() throws {
        // GIVEN
        let env: [String: String] = [:]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(
            issuerIDOverride: "i",
            privateKeyIDOverride: "k",
            privateKeyOverride: Self.sampleBase64,
            environment: env
        )

        // THEN
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given invalid override when resolve then throws invalid base 64 private key`() throws {
        // GIVEN
        let env: [String: String] = [:]

        // WHEN / THEN
        #expect(throws: SecurityError.invalidBase64PrivateKey) {
            try AppleAPICredentialsResolver.resolve(
                issuerIDOverride: "i",
                privateKeyIDOverride: "k",
                privateKeyOverride: "%%%not-base64-and-not-pem%%%",
                environment: env
            )
        }
    }

    @Test
    func `given both envs when resolve then gitlab takes precedence`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "gitlab",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "gitlab",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.sampleBase64,
            "APP_STORE_CONNECT_ISSUER_ID": "legacy",
            "APP_STORE_CONNECT_KEY_ID": "legacy",
            "APP_STORE_CONNECT_PRIVATE_KEY": "legacy-pem"
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(environment: env)

        // THEN
        #expect(credentials.issuerID == "gitlab")
        #expect(credentials.privateKeyID == "gitlab")
        #expect(credentials.privateKey == Self.samplePEM)
    }

    @Test
    func `given missing issuer id when resolve then throws`() throws {
        // GIVEN
        let env: [String: String] = [
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "k",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.sampleBase64
        ]

        // WHEN / THEN
        #expect(throws: SecurityError.missingAppStoreConnectIssuerID) {
            try AppleAPICredentialsResolver.resolve(environment: env)
        }
    }

    @Test
    func `given missing key id when resolve then throws`() throws {
        // GIVEN
        let env: [String: String] = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "i",
            "APP_STORE_CONNECT_API_KEY_KEY": Self.sampleBase64
        ]

        // WHEN / THEN
        #expect(throws: SecurityError.missingAppStoreConnectKeyID) {
            try AppleAPICredentialsResolver.resolve(environment: env)
        }
    }

    @Test
    func `given missing private key when resolve then throws`() throws {
        // GIVEN
        let env: [String: String] = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "i",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "k"
        ]

        // WHEN / THEN
        #expect(throws: SecurityError.missingAppStoreConnectPrivateKey) {
            try AppleAPICredentialsResolver.resolve(environment: env)
        }
    }

    @Test
    func `given invalid base 64 when resolve then throws invalid base 64 private key`() throws {
        // GIVEN
        let env: [String: String] = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "i",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "k",
            "APP_STORE_CONNECT_API_KEY_KEY": "%%%not-base64%%%",
            "APP_STORE_CONNECT_API_KEY_IS_KEY_CONTENT_BASE64": "true"
        ]

        // WHEN / THEN
        #expect(throws: SecurityError.invalidBase64PrivateKey) {
            try AppleAPICredentialsResolver.resolve(environment: env)
        }
    }

    @Test
    func `given empty string in env when resolve then treated as unset`() throws {
        // GIVEN
        let env = [
            "APP_STORE_CONNECT_API_KEY_ISSUER_ID": "",
            "APP_STORE_CONNECT_API_KEY_KEY_ID": "",
            "APP_STORE_CONNECT_API_KEY_KEY": "",
            "APP_STORE_CONNECT_ISSUER_ID": "fallback-issuer",
            "APP_STORE_CONNECT_KEY_ID": "fallback-key-id",
            "APP_STORE_CONNECT_PRIVATE_KEY": "fallback-pem"
        ]

        // WHEN
        let credentials = try AppleAPICredentialsResolver.resolve(environment: env)

        // THEN
        #expect(credentials.issuerID == "fallback-issuer")
        #expect(credentials.privateKeyID == "fallback-key-id")
        #expect(credentials.privateKey == "fallback-pem")
    }
}

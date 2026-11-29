import CommandLineKit
import Foundation
import Path

/// A throwaway self-signed identity (`.cer` + password-protected `.p12`) generated with openssl.
struct SigningIdentityFixture: Sendable {
    let commonName: String
    let cer: AbsolutePath
    let p12: AbsolutePath
    let p12Password: String

    /// `/usr/bin/openssl` is LibreSSL on macOS, whose legacy PKCS#12 output `security import` accepts.
    static func make(
        in directory: AbsolutePath,
        commonName: String = "Apple Development: Functional Test (\(UUID().uuidString.prefix(8)))",
        p12Password: String = "functional-p12"
    ) async throws -> Self {
        let key = directory.appending(component: "identity-key.pem")
        let pem = directory.appending(component: "identity-cert.pem")
        let cer = directory.appending(component: "identity.cer")
        let p12 = directory.appending(component: "identity.p12")

        try await openssl([
            "req", "-x509", "-newkey", "rsa:2048", "-nodes",
            "-keyout", key.pathString, "-out", pem.pathString,
            "-days", "2", "-subj", "/CN=\(commonName)"
        ])
        try await openssl(["x509", "-in", pem.pathString, "-outform", "DER", "-out", cer.pathString])
        try await openssl([
            "pkcs12", "-export",
            "-inkey", key.pathString, "-in", pem.pathString,
            "-name", commonName,
            "-out", p12.pathString, "-passout", "pass:\(p12Password)"
        ])
        return Self(commonName: commonName, cer: cer, p12: p12, p12Password: p12Password)
    }

    private static func openssl(_ arguments: [String]) async throws {
        _ = try await CommandRunner.run(.init("/usr/bin/openssl", arguments: arguments))
    }
}

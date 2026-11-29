import ArgumentParser
import Foundation
import Path
import SecurityKit

@main
struct MatchCLI: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "match",
        abstract: "Install provisioning profiles and certificates, manage keychains and encrypted signing files.",
        version: "0.1.0",
        subcommands: [
            MatchCerts.self,
            MatchProfiles.self,
            MatchInstall.self,
            MatchDeleteProfiles.self,
            Keychain.self,
            Encryption.Encrypt.self,
            Encryption.Decrypt.self,
            PushEncryption.self
        ]
    )
}

extension MatchCertType: ExpressibleByArgument {
    public static var allValueStrings: [String] {
        allCases.map(\.rawValue)
    }
}

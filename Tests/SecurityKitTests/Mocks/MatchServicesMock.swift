import Foundation
import Path
@testable import SecurityKit

final class MatchServicesMock: MatchServices, @unchecked Sendable {
    // MARK: - installProfiles

    var installProfilesReceivedDirectory: AbsolutePath?
    var installProfilesThrowableError: Error?

    func installProfiles(
        _: String,
        type _: MatchCertType,
        directory: AbsolutePath,
        formats _: Set<ProvisioningProfileFormat>
    ) async throws -> MatchInstalledProfiles {
        installProfilesReceivedDirectory = directory
        if let error = installProfilesThrowableError {
            throw error
        }
        return MatchInstalledProfiles(installed: [], replaced: [])
    }

    // MARK: - installCertificates

    var installCertificatesReceivedDirectory: AbsolutePath?
    var installCertificatesThrowableError: Error?

    func installCertificates(
        appName _: String?,
        type _: MatchCertType,
        directory: AbsolutePath,
        keychain _: String?,
        keychainPassword _: String,
        p12Password _: String?,
        platforms _: Set<MatchPlatform>,
        formats _: Set<CertificateFormat>
    ) async throws -> MatchInstalledCertificates {
        installCertificatesReceivedDirectory = directory
        let certs = directory.appending(components: "TEAM", "certs")
        try FileManager.default.createDirectory(atPath: certs.pathString, withIntermediateDirectories: true)
        let p12 = certs.appending(component: "dist.p12")
        FileManager.default.createFile(atPath: p12.pathString, contents: Data("p12".utf8))
        FileManager.default.createFile(atPath: p12.pathString + ".backup", contents: Data("p12".utf8))
        if let error = installCertificatesThrowableError {
            throw error
        }
        return MatchInstalledCertificates(keychain: directory, imported: [p12], skipped: [])
    }

    // MARK: - deleteProfiles

    func deleteProfiles() throws {}
}

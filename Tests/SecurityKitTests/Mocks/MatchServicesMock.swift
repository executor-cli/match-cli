import Foundation
import Path
@testable import SecurityKit

final class MatchServicesMock: MatchServices, @unchecked Sendable {
    // MARK: - installProfiles

    var installProfilesCallsCount = 0
    var installProfilesReturnValue = MatchInstalledProfiles(installed: [], replaced: [])

    func installProfiles(
        _: String,
        type _: MatchCertType,
        directory _: AbsolutePath,
        formats _: Set<ProvisioningProfileFormat>
    ) async throws -> MatchInstalledProfiles {
        installProfilesCallsCount += 1
        return installProfilesReturnValue
    }

    // MARK: - installCertificates

    var installCertificatesCallsCount = 0
    var installCertificatesReceivedKeychains: [String?] = []
    var installCertificatesReturnValue = MatchInstalledCertificates(
        keychain: AbsolutePath.root.appending(components: "tmp", "login.keychain-db"),
        imported: [],
        skipped: []
    )

    func installCertificates(
        appName _: String?,
        type _: MatchCertType,
        directory _: AbsolutePath,
        keychain: String?,
        keychainPassword _: String,
        p12Password _: String?,
        platforms _: Set<MatchPlatform>,
        formats _: Set<CertificateFormat>
    ) async throws -> MatchInstalledCertificates {
        installCertificatesCallsCount += 1
        installCertificatesReceivedKeychains.append(keychain)
        return installCertificatesReturnValue
    }

    // MARK: - deleteProfiles

    func deleteProfiles() throws {}
}

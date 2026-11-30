import Foundation

public protocol MatchRegex: Sendable {
    func profiles(
        type: MatchCertType,
        appName: String,
        teamID: String?,
        formats: Set<ProvisioningProfileFormat>
    ) -> String

    func certs(
        type: MatchCertType,
        platforms: Set<MatchPlatform>,
        teamID: String?,
        formats: Set<CertificateFormat>
    ) -> String
}

extension MatchRegex {
    func teamIDPrefix(_ teamID: String?) -> String {
        if let teamID {
            "(^|/)\(NSRegularExpression.escapedPattern(for: teamID))/(.*/)?"
        } else {
            ".*/"
        }
    }
}

struct MatchRegexDefault: MatchRegex, Sendable {
    func profiles(
        type: MatchCertType,
        appName: String,
        teamID: String?,
        formats: Set<ProvisioningProfileFormat>
    ) -> String {
        "\(teamIDPrefix(teamID))\(type.rawValue)/\(appName)/[^/]+\\.(mobileprovision|provisionprofile)$"
    }

    func certs(
        type: MatchCertType,
        platforms: Set<MatchPlatform>,
        teamID: String?,
        formats: Set<CertificateFormat>
    ) -> String {
        let certificateTypes = platforms.flatMap { type.certificateTypes(usingPlatform: $0) }
        return "\(teamIDPrefix(teamID))certs/(\(certificateTypes.joined(separator: "|")))/.*\\.(cer|p12)$"
    }
}

struct MatchRegexFastlane: MatchRegex, Sendable {
    func profiles(
        type: MatchCertType,
        appName: String,
        teamID: String?,
        formats: Set<ProvisioningProfileFormat>
    ) -> String {
        "\(teamIDPrefix(teamID))profiles/\(type.rawValue)/.*\(appName)[^/]*\\.(provisionprofile|mobileprovision)$"
    }

    func certs(
        type: MatchCertType,
        platforms: Set<MatchPlatform>,
        teamID: String?,
        formats: Set<CertificateFormat>
    ) -> String {
        let certificateTypes = platforms.flatMap { type.certificateTypes(usingPlatform: $0) }
        return "\(teamIDPrefix(teamID))certs/(\(certificateTypes.joined(separator: "|")))/.*\\.(cer|p12)$"
    }
}

struct MatchRegexOptimized: MatchRegex, Sendable {
    func profiles(
        type: MatchCertType,
        appName: String,
        teamID: String?,
        formats: Set<ProvisioningProfileFormat>
    ) -> String {
        let fileExtensions = formats.map(\.fileExtension).joined(separator: "|")
        return "\(teamIDPrefix(teamID))\(type.rawValue)/\(appName)/[^/]+\\.(\(fileExtensions))$"
    }

    func certs(
        type: MatchCertType,
        platforms: Set<MatchPlatform>,
        teamID: String?,
        formats: Set<CertificateFormat>
    ) -> String {
        let fileExtensions = formats.map(\.fileExtension).joined(separator: "|")
        let certificateTypes = Array(Set(platforms.flatMap { type.certificateTypes(usingPlatform: $0) }))
        return "\(teamIDPrefix(teamID))certs/\(type.certificateFolder)/(\(certificateTypes.joined(separator: "|")))\\.(\(fileExtensions))$"
    }
}

public enum MatchRegexFactory: Sendable {
    public enum MatchRegexType: String, CaseIterable, Sendable {
        case `default`
        case fastlane
        case optimized
    }

    public static func make(
        regexType: MatchRegexType = .default
    ) -> MatchRegex {
        switch regexType {
        case .default:
            MatchRegexDefault()
        case .fastlane:
            MatchRegexFastlane()
        case .optimized:
            MatchRegexOptimized()
        }
    }
}

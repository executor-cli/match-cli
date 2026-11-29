import Foundation
import Path
import Testing
@testable import SecurityKit

@Suite("MatchSourceNoop")
struct MatchSourceNoopTests {
    private let directory: AbsolutePath = .temporary

    @Test
    func `given fetch certificates when called then throws noop match source invoked`() async throws {
        let source = MatchSourceFactory.makeNoop()

        await #expect(throws: SecurityError.noopMatchSourceInvoked) {
            _ = try await source.fetchCertificates(
                appName: "fr.example.app",
                type: .appstore,
                into: directory,
                platforms: [.iOS],
                formats: [.cer]
            )
        }
    }

    @Test
    func `given fetch profiles when called then throws noop match source invoked`() async throws {
        let source = MatchSourceFactory.makeNoop()

        await #expect(throws: SecurityError.noopMatchSourceInvoked) {
            _ = try await source.fetchProfiles(
                appName: "fr.example.app",
                type: .appstore,
                into: directory,
                formats: [.mobileProvision]
            )
        }
    }

    @Test
    func `given dry run certificates when called then throws noop match source invoked`() async throws {
        let source = MatchSourceFactory.makeNoop()

        await #expect(throws: SecurityError.noopMatchSourceInvoked) {
            _ = try await source.dryRunCertificates(
                appName: "fr.example.app",
                type: .appstore,
                into: directory,
                platforms: [.iOS],
                formats: [.cer]
            )
        }
    }

    @Test
    func `given dry run profiles when called then throws noop match source invoked`() async throws {
        let source = MatchSourceFactory.makeNoop()

        await #expect(throws: SecurityError.noopMatchSourceInvoked) {
            _ = try await source.dryRunProfiles(
                appName: "fr.example.app",
                type: .appstore,
                into: directory,
                formats: [.mobileProvision]
            )
        }
    }

    @Test
    func `given factory make noop when called then returns noop implementation`() async throws {
        let source = MatchSourceFactory.makeNoop()

        await #expect(throws: SecurityError.noopMatchSourceInvoked) {
            _ = try await source.fetchCertificates(
                appName: nil,
                type: .development,
                into: directory,
                platforms: [.iOS],
                formats: [.cer]
            )
        }
    }
}

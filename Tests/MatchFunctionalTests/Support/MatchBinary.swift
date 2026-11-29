import CommandLineKit
import Foundation

/// Runs the `match` executable built next to the test bundle.
enum MatchBinary {
    /// `MATCH_BINARY` overrides the lookup (e.g. to test an installed release).
    static var path: String {
        if let override = ProcessInfo.processInfo.environment["MATCH_BINARY"] {
            return override
        }
        return productsDirectory.appendingPathComponent("match").path
    }

    static func run(
        _ arguments: [String],
        environment: [String: String] = [:]
    ) async throws -> CommandResult {
        do {
            return try await CommandRunner.run(.init(path, arguments: arguments, environment: environment))
        } catch let CommandError.nonZeroExit(result) {
            return result
        }
    }

    private static var productsDirectory: URL {
#if os(macOS)
        Bundle(for: BundleToken.self).bundleURL.deletingLastPathComponent()
#else
        Bundle.main.bundleURL
#endif
    }
}

private final class BundleToken {}

extension CommandResult {
    var output: String {
        String(decoding: stdout, as: UTF8.self) + String(decoding: stderr, as: UTF8.self)
    }
}

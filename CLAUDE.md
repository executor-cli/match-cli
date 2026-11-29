# match-cli

Swift CLI (`match`) plus the `SecurityKit` library, extracted from executor's `security` command.
executor consumes `SecurityKit` for `xcodebuild archive --with-build-keychain` and `deploy notarize`,
so keep its public API source-compatible or version both together.

## Layout

- `Sources/match/` — ArgumentParser command tree (`MatchCLI.swift` is the root).
- `Sources/SecurityKit/` — services, use cases, orchestrators.
- `Sources/ExecutorCore/`, `Sources/CommandLineKitExtensions/` — copied from executor (paths, env vars,
  command error descriptions). Copied, not shared: change them here only when match needs it.
- `Scripts/check_match_s3_fetch.sh` — manual end-to-end check, not wired into CI.

All tasks live in `mise.toml` (`build`, `build-release`, `test`, `lint`, `format`, `install`).
Run commands with `CommandRunner.run(.init(executable, arguments: [...]))` from swift-command-line-kit:
one argument per token, never through `zsh -c`.

## Logging — every orchestrator logs every step

When `codesign` fails later in a pipeline, the cause is almost always a quietly-succeeded keychain or
match step, so:

- Each public orchestrator entry point takes `logger: any LoggerWrapper` and `verbose: Bool = false`.
- Each operation is a small private function with a domain name (`fetchCertificateFiles`,
  `resolveKeychainPath`, `unlockTargetKeychain`), not a generic `runStep("name") { }` wrapper.
- One `.debug` line before and after each step; failures are always `.error` and propagate.
- Prefix every line with `[component-name]` (e.g. `[match-install]`).
- Reference: `Sources/SecurityKit/Services/MatchServices/Implementations/MatchServicesDefault.swift`.

## Services — expose only the protocol + factory

Each service exposes a public protocol and a public `*Factory` enum with
`static func make(...) -> any <Protocol>`. The concrete `*Default` stays internal. Test doubles are
named `<Protocol>Mock`. New tests use Swift Testing.

# match

Install iOS/macOS signing assets (certificates and provisioning profiles) from AWS S3 or the
App Store Connect API, manage macOS keychains, and encrypt/decrypt signing files.

Extracted from [executor](https://github.com/executor-cli/executor)'s `security` command:
`executor security <cmd>` is now `match <cmd>` (`executor security match install` → `match install`).

## Install

```bash
mise use -g "github:executor-cli/match-cli"   # once a release is published
# or from source
mise run install                              # builds and installs to ~/.local/bin
```

## Commands

```
match certs|profiles|install remote-storage|apple-developer-api ...
match delete-profiles
match keychain create|unlock|lock|delete|import|find|list-certs ...
match encrypt | decrypt | push
```

Run `match help <subcommand>` for the options.

- [docs/usage.md](docs/usage.md) — options, env vars, install steps, bucket layout, encryption format
- [docs/fastlane-match-comparison.md](docs/fastlane-match-comparison.md) — differences with fastlane match and the alignment plan

## Library

The `SecurityKit` library product (keychain, OpenSSL, codesign, match services) is what executor's
`xcodebuild archive --with-build-keychain` and `deploy notarize` build on:

```swift
.package(url: "https://github.com/executor-cli/match-cli.git", from: "0.1.0")
// .product(name: "SecurityKit", package: "match-cli")
```

## Development

```bash
mise install
mise run build
mise run test
mise run test-functional        # real openssl/security + the built `match`, local folder instead of S3
mise run lint
mise run check_match_s3_fetch   # manual end-to-end check (needs AWS_* + ENCRYPTION_SECRET + P12_PASSWORD)
```

## License

MIT

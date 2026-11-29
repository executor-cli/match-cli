// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "match-cli",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SecurityKit", targets: ["SecurityKit"]),
        .executable(name: "match", targets: ["match"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.6.0"),
        .package(url: "https://github.com/tuist/Path", exact: "0.3.8"),
        .package(url: "https://github.com/amine2233/swift-remote-files-storage.git", from: "1.0.1"),
        .package(url: "https://github.com/amine2233/swift-command-line-kit.git", exact: "1.1.0"),
        .package(url: "https://github.com/apple/swift-nio-ssl", from: "2.36.0"),
        .package(url: "https://github.com/amine2233/swift-logger-kit.git", from: "1.0.0"),
        .package(url: "https://github.com/amine2233/apple-developer-api.git", from: "1.0.2")
    ],
    targets: [
        .executableTarget(
            name: "match",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "CommandLineKit", package: "swift-command-line-kit"),
                .target(name: "ExecutorCore"),
                .target(name: "SecurityKit"),
                .product(name: "Path", package: "Path"),
                .product(name: "LoggingKitWrapper", package: "swift-logger-kit")
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "SecurityKit",
            dependencies: [
                .product(name: "RemoteFilesStorage", package: "swift-remote-files-storage"),
                .product(name: "RemoteFilesStorageAWSS3", package: "swift-remote-files-storage"),
                .product(
                    name: "AppleDeveloperAPI",
                    package: "apple-developer-api",
                    condition: .when(platforms: [.macOS])
                ),
                .target(name: "ExecutorCore"),
                .product(name: "CommandLineKit", package: "swift-command-line-kit"),
                .target(name: "CommandLineKitExtensions"),
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "Path", package: "Path"),
                .product(name: "LoggingKitWrapper", package: "swift-logger-kit")
            ]
        ),
        .testTarget(
            name: "SecurityKitTests",
            dependencies: [
                .target(name: "SecurityKit"),
                .product(name: "LoggingKitWrapper", package: "swift-logger-kit"),
                .product(name: "CommandLineKit", package: "swift-command-line-kit"),
                .product(
                    name: "AppleDeveloperAPI",
                    package: "apple-developer-api",
                    condition: .when(platforms: [.macOS])
                )
            ]
        ),
        .testTarget(
            name: "MatchFunctionalTests",
            dependencies: [
                .target(name: "SecurityKit"),
                .target(name: "match"),
                .product(name: "CommandLineKit", package: "swift-command-line-kit"),
                .product(name: "LoggingKitWrapper", package: "swift-logger-kit"),
                .product(name: "Path", package: "Path"),
                .product(name: "RemoteFilesStorage", package: "swift-remote-files-storage")
            ]
        ),
        .target(
            name: "ExecutorCore",
            dependencies: [.product(name: "Path", package: "Path")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "ExecutorCoreTests",
            dependencies: [.target(name: "ExecutorCore")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "CommandLineKitExtensions",
            dependencies: [.product(name: "CommandLineKit", package: "swift-command-line-kit")]
        ),
        .testTarget(
            name: "CommandLineKitExtensionsTests",
            dependencies: [
                .product(name: "CommandLineKit", package: "swift-command-line-kit"),
                .target(name: "CommandLineKitExtensions")
            ]
        )
    ]
)

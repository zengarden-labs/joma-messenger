// swift-tools-version: 5.9
// Copper's native side on iOS (D-29): the Rust library (crates/copper-mobile, built by
// `mobile/tools/build.sh ios-rust` into ~/builds/copper-mobile/ios/lib, or
// $COPPER_MOBILE_IOS_LIB) and libjami's static libraries (ios/build.sh, ~/builds/copper-ios/jami
// or $COPPER_IOS_JAMI), linked into the app as ios/app/Package.swift links them.
import Foundation
import PackageDescription

let env = ProcessInfo.processInfo.environment
let home = FileManager.default.homeDirectoryForCurrentUser.path
let rust = env["COPPER_MOBILE_IOS_LIB"] ?? home + "/builds/copper-mobile/ios/lib"
let jami = env["COPPER_IOS_JAMI"] ?? home + "/builds/copper-ios/jami"
let jamiLibs = ((try? FileManager.default.contentsOfDirectory(atPath: jami + "/lib")) ?? [])
    .filter { $0.hasPrefix("lib") && $0.hasSuffix(".a") }
    .sorted()
    .map { "-l" + $0.dropFirst(3).dropLast(2) }

let package = Package(
    name: "copper_native",
    platforms: [.iOS("15.0")],
    products: [
        .library(name: "copper-native", targets: ["copper_native"]),
    ],
    targets: [
        .target(
            name: "copper_native",
            linkerSettings: [
                .unsafeFlags(["-L\(rust)", "-lcopper_mobile", "-L\(jami)/lib"] + jamiLibs),
                .linkedLibrary("c++"), .linkedLibrary("iconv"), .linkedLibrary("z"),
                .linkedLibrary("resolv"), .linkedLibrary("bz2"),
                .linkedFramework("Foundation"), .linkedFramework("Security"),
                .linkedFramework("SystemConfiguration"), .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox"), .linkedFramework("CoreAudio"),
                .linkedFramework("CoreMedia"), .linkedFramework("CoreVideo"),
                .linkedFramework("VideoToolbox"), .linkedFramework("CoreGraphics"),
                .linkedFramework("UIKit"), .linkedFramework("Network"),
                .linkedFramework("CFNetwork"),
            ]
        ),
    ]
)

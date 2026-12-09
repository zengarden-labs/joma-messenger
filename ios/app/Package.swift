// swift-tools-version: 6.0
// joma for iOS: a SwiftUI app on libjami. libjami is built by ios/build.sh (on any Linux
// machine) into ~/builds/joma-ios/jami, or $JOMA_IOS_JAMI; `xtool dev` builds this
// package, signs it and installs it on the iPhone over USB.
import Foundation
import PackageDescription

let jami = ProcessInfo.processInfo.environment["JOMA_IOS_JAMI"]
    ?? FileManager.default.homeDirectoryForCurrentUser.path + "/builds/joma-ios/jami"
// Every static library ios/build.sh left in jami/lib (libjami-core and its contribs).
let jamiLibs = ((try? FileManager.default.contentsOfDirectory(atPath: jami + "/lib")) ?? [])
    .filter { $0.hasPrefix("lib") && $0.hasSuffix(".a") }
    .sorted()
    .map { "-l" + $0.dropFirst(3).dropLast(2) }

let package = Package(
    name: "Joma",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        // xtool: exactly one library product, the app.
        .library(name: "Joma", targets: ["Joma"]),
    ],
    targets: [
        .target(
            name: "JamiBridge",
            cxxSettings: [
                .unsafeFlags(["-I\(jami)/include", "-I\(jami)/include/jami"]),
                // The phones' libjami calls exposed services "shared" (jami_shim.cpp).
                .define("JOMA_JAMI_SHARED_SERVICES"),
            ],
            linkerSettings: [
                .unsafeFlags(["-L\(jami)/lib"] + jamiLibs),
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
        .target(name: "Joma", dependencies: ["JamiBridge"]),
    ],
    cxxLanguageStandard: .cxx20
)

// swift-tools-version: 5.9
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "LUCID iOS",
    platforms: [.iOS("17.0")],
    products: [
        .iOSApplication(
            name: "LUCID",
            targets: ["AppModule"],
            bundleIdentifier: "design.xihe.lucid.nativehome",
            displayVersion: "0.9.2",
            bundleVersion: "28",
            appIcon: .placeholder(icon: .pencil),
            accentColor: .presetColor(.green),
            supportedDeviceFamilies: [.pad, .phone],
            supportedInterfaceOrientations: [
                .portrait, .landscapeLeft, .landscapeRight,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ],
            capabilities: [
                .microphone(purposeString: "用于在你点击说一句后录入此刻的思绪。"),
                .speechRecognition(purposeString: "用于将你主动输入的语音转换为可编辑文字；本版本只启用设备端识别。")
            ]
        )
    ],
    targets: [.executableTarget(name: "AppModule")],
    swiftLanguageVersions: [.v5]
)

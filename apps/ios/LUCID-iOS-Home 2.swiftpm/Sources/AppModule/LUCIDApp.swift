import SwiftUI
import UIKit

@main
@MainActor
struct LUCIDApp: App {
    @StateObject private var store = ThoughtStore()
    @AppStorage("lucid.nativehome.appearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .tint(Theme.accent)
                .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        }
    }
}

enum Theme {
    // 松林绿承担操作，浅亚麻承托内容；暖黄只作小面积点缀。
    static let accent = adaptive(light: 0x1F6F50, dark: 0xA4D6B7)
    static let actionFill = adaptive(light: 0x1F6F50, dark: 0x285B43)
    static let mint = adaptive(light: 0x2E8B57, dark: 0x92CBA7)
    static let background = adaptive(light: 0xF8F5EE, dark: 0x1B1B1B)
    static let surface = adaptive(light: 0xFFFCF5, dark: 0x272B26)
    static let ink = adaptive(light: 0x1B1B1B, dark: 0xF4EAD5)
    static let secondary = adaptive(light: 0x66695E, dark: 0xB8BBAF)
    static let selected = adaptive(light: 0xE5EFE4, dark: 0x2C4132)
    static let linen = adaptive(light: 0xF4EAD5, dark: 0x36342A)
    static let saffron = adaptive(light: 0xF4C430, dark: 0xF4C430)
    static let citrus = adaptive(light: 0xFFB703, dark: 0xFFB703)
    static let warmInk = adaptive(light: 0x1B1B1B, dark: 0x1B1B1B)

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255,
                alpha: 1
            )
        })
    }
}

// 类型在选择、问题、分类反馈和回看中始终使用同一套语义色。
extension ThoughtKind {
    var color: Color {
        switch self {
        case .fact: return Theme.adaptive(light: 0x4B6B74, dark: 0xB0CDD2)
        case .feeling: return Theme.adaptive(light: 0x925F63, dark: 0xE4BCC0)
        case .guess: return Theme.adaptive(light: 0x786788, dark: 0xD4C3DE)
        case .action: return Theme.accent
        }
    }

    var selectionFill: Color {
        switch self {
        case .fact: return Theme.adaptive(light: 0x4B6B74, dark: 0x3C5961)
        case .feeling: return Theme.adaptive(light: 0x925F63, dark: 0x774D52)
        case .guess: return Theme.adaptive(light: 0x786788, dark: 0x62516F)
        case .action: return Theme.actionFill
        }
    }

    var softBackground: Color {
        switch self {
        case .fact: return Theme.adaptive(light: 0xEBF0EC, dark: 0x283537)
        case .feeling: return Theme.adaptive(light: 0xF4EAE4, dark: 0x3C2D2E)
        case .guess: return Theme.adaptive(light: 0xF0EBF0, dark: 0x342D3C)
        case .action: return Theme.selected
        }
    }
}

struct ActionPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.87 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct NativeGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Theme.surface, in: Capsule())
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}

struct NativePrimaryButton: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 26.0, *), !reduceTransparency {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .tint(Theme.actionFill)
        .foregroundStyle(.white)
    }
}

struct NativeSecondaryButton: ViewModifier {
    var circular = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 26.0, *), !reduceTransparency {
                content.buttonStyle(.glass)
            } else {
                content.buttonStyle(.bordered)
            }
        }
        .controlSize(.large)
        .buttonBorderShape(circular ? .circle : .capsule)
        .tint(Theme.accent)
        .foregroundStyle(Theme.accent)
    }
}

struct NativeControlGroup<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    @ViewBuilder var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 12) { content }
        } else {
            content
        }
    }
}

private struct NativeBottomBar<Bar: View>: ViewModifier {
    let bar: Bar
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.safeAreaBar(edge: VerticalEdge.bottom, spacing: 0) {
                bar.background { if reduceTransparency { Theme.background } }
            }
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) {
                bar.background {
                    if reduceTransparency { Theme.background }
                    else { Rectangle().fill(.regularMaterial) }
                }
            }
        }
    }
}

extension View {
    func nativeBottomBar<Bar: View>(@ViewBuilder content: () -> Bar) -> some View {
        modifier(NativeBottomBar(bar: content()))
    }
}

struct PageSheetSizing: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.presentationSizing(.page)
        } else {
            content
        }
    }
}

struct FormSheetSizing: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.presentationSizing(.form)
        } else {
            content
        }
    }
}

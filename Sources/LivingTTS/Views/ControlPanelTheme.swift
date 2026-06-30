import SwiftUI
import AppKit

enum ControlPanelTheme {
    static let canvas = adaptive(light: (0.984, 0.98, 0.969), dark: (0.071, 0.075, 0.078))
    static let surface = adaptive(light: (1, 1, 1), dark: (0.118, 0.122, 0.129))
    static let mutedSurface = adaptive(light: (0.973, 0.969, 0.957), dark: (0.165, 0.169, 0.173))
    static let border = adaptive(light: (0.918, 0.914, 0.902), dark: (0.255, 0.263, 0.275))
    static let primaryText = adaptive(light: (0.129, 0.137, 0.145), dark: (0.945, 0.941, 0.922))
    static let secondaryText = adaptive(light: (0.466, 0.455, 0.426), dark: (0.706, 0.698, 0.667))
    static let accentBlueFill = adaptive(light: (0.882, 0.953, 0.996), dark: (0.122, 0.259, 0.345))
    static let accentBlueText = adaptive(light: (0.122, 0.424, 0.624), dark: (0.561, 0.792, 0.941))
    static let accentGreenFill = adaptive(light: (0.929, 0.953, 0.925), dark: (0.137, 0.235, 0.153))
    static let accentGreenText = adaptive(light: (0.204, 0.396, 0.22), dark: (0.616, 0.82, 0.62))
    static let accentYellowFill = adaptive(light: (0.984, 0.953, 0.859), dark: (0.318, 0.247, 0.098))
    static let accentYellowText = adaptive(light: (0.584, 0.392, 0.0), dark: (0.941, 0.761, 0.388))
    static let accentRedFill = adaptive(light: (0.992, 0.922, 0.925), dark: (0.345, 0.137, 0.145))
    static let accentRedText = adaptive(light: (0.624, 0.184, 0.176), dark: (0.961, 0.624, 0.604))
    static let controlFill = adaptive(light: (0.996, 0.994, 0.988), dark: (0.153, 0.157, 0.165))
    static let controlBorder = adaptive(light: (0.765, 0.753, 0.718), dark: (0.435, 0.439, 0.42))
    static let controlPressedFill = adaptive(light: (0.94, 0.936, 0.918), dark: (0.204, 0.212, 0.22))
    static let primaryActionFill = adaptive(light: (0.129, 0.137, 0.145), dark: (0.118, 0.373, 0.58))
    static let primaryActionPressedFill = adaptive(light: (0.2, 0.2, 0.2), dark: (0.09, 0.286, 0.451))
    static let primaryActionText = Color.white

    private static func adaptive(
        light: (red: Double, green: Double, blue: Double),
        dark: (red: Double, green: Double, blue: Double)
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let bestMatch = appearance.bestMatch(from: [.darkAqua, .aqua])
            let color = bestMatch == .darkAqua ? dark : light
            return NSColor(
                srgbRed: color.red,
                green: color.green,
                blue: color.blue,
                alpha: 1
            )
        })
    }
}

struct ControlPanelCard<Content: View>: View {
    let title: String
    let eyebrow: String?
    @ViewBuilder let content: Content

    init(title: String, eyebrow: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.eyebrow = eyebrow
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                if let eyebrow {
                    Text(eyebrow.uppercased())
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(ControlPanelTheme.secondaryText)
                }

                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.primaryText)
            }

            content
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ControlPanelTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ControlPanelTheme.border, lineWidth: 1)
        )
    }
}

struct ControlPanelBadge: View {
    let text: String
    let fill: Color
    let foreground: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(fill)
            )
    }
}

extension ControlPanelTheme {
    static func badgeDescriptor(for state: PlaybackState) -> (text: String, fill: Color, foreground: Color) {
        switch state {
        case .idle:
            return ("Ready", accentGreenFill, accentGreenText)
        case .capturing, .cleaning, .preparingSpeech:
            return ("Working", accentYellowFill, accentYellowText)
        case .speaking:
            return ("Reading", accentBlueFill, accentBlueText)
        case .paused:
            return ("Paused", accentBlueFill, accentBlueText)
        case .error:
            return ("Needs Attention", accentRedFill, accentRedText)
        }
    }
}

struct ControlPanelPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlPanelPrimaryButton(configuration: configuration)
    }
}

struct ControlPanelSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlPanelSecondaryButton(configuration: configuration)
    }
}

struct ControlPanelIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlPanelIconButton(configuration: configuration)
    }
}

struct ControlPanelHeaderButtonStyle: ButtonStyle {
    let isActive: Bool

    func makeBody(configuration: Configuration) -> some View {
        ControlPanelHeaderButton(configuration: configuration, isActive: isActive)
    }
}

struct ControlPanelSectionLabel: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(ControlPanelTheme.primaryText)

            if let detail {
                Text(detail)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(ControlPanelTheme.secondaryText)
            }
        }
    }
}

struct ControlPanelKeyboardBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(ControlPanelTheme.secondaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(ControlPanelTheme.mutedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(ControlPanelTheme.border, lineWidth: 1)
            )
    }
}

private struct ControlPanelPrimaryButton: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(ControlPanelTheme.primaryActionText.opacity(isEnabled ? 1 : 0.7))
            .labelStyle(.titleAndIcon)
            .frame(minWidth: 142, minHeight: 42)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(
                isEnabled
                    ? (configuration.isPressed ? ControlPanelTheme.primaryActionPressedFill : ControlPanelTheme.primaryActionFill)
                    : ControlPanelTheme.secondaryText.opacity(0.45)
            )
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .scaleEffect(configuration.isPressed && isEnabled ? 0.985 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct ControlPanelSecondaryButton: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(ControlPanelTheme.primaryText.opacity(isEnabled ? 1 : 0.5))
            .labelStyle(.titleAndIcon)
            .frame(minWidth: 108, minHeight: 42)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isEnabled ? ControlPanelTheme.controlFill : ControlPanelTheme.mutedSurface.opacity(0.8))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(ControlPanelTheme.controlBorder.opacity(isEnabled ? 1 : 0.55), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .opacity(configuration.isPressed && isEnabled ? 0.82 : 1)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.985 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct ControlPanelIconButton: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(ControlPanelTheme.primaryText.opacity(isEnabled ? 1 : 0.45))
            .frame(width: 34, height: 34)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isEnabled ? ControlPanelTheme.mutedSurface : ControlPanelTheme.mutedSurface.opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(ControlPanelTheme.border.opacity(isEnabled ? 1 : 0.6), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .opacity(configuration.isPressed && isEnabled ? 0.78 : 1)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct ControlPanelHeaderButton: View {
    let configuration: ButtonStyle.Configuration
    let isActive: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(isActive ? ControlPanelTheme.accentBlueText : ControlPanelTheme.primaryText)
            .labelStyle(.titleAndIcon)
            .frame(minWidth: 92, minHeight: 34)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(backgroundFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isActive ? ControlPanelTheme.accentBlueText.opacity(0.35) : ControlPanelTheme.controlBorder, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .opacity(isEnabled ? 1 : 0.55)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.985 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }

    private var backgroundFill: Color {
        if configuration.isPressed && isEnabled {
            return isActive ? ControlPanelTheme.accentBlueFill.opacity(0.82) : ControlPanelTheme.controlPressedFill
        }

        return isActive ? ControlPanelTheme.accentBlueFill : ControlPanelTheme.controlFill
    }
}

import AppKit
import SwiftUI

// Swapview's own controls for Settings and onboarding. They keep native roles (button, switch with an On/Off
// value), work from the keyboard with a grease-pencil focus ring, and show state by shape as well as colour.

/// A 2 pt focus ring in `mark`, drawn when the control has keyboard focus.
struct FocusRing: ViewModifier {
    @Environment(\.isFocused) private var isFocused
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: radius + 3, style: .continuous)
                    .inset(by: -3)
                    .stroke(Palette.mark.color, lineWidth: Stroke.focus)
            }
        }
    }
}

// MARK: - Switch

/// 34 × 20. Off: an outlined paper track with an ink knob. On: a solid ink track with a paper knob.
public struct SwitchStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        SwitchBody(configuration: configuration)
    }

    struct SwitchBody: View {
        let configuration: Configuration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Button {
                withAnimation(Motion.animation(Motion.control, reduceMotion: reduceMotion)) {
                    configuration.isOn.toggle()
                }
            } label: {
                HStack(spacing: Spacing.m) {
                    configuration.label
                    Spacer(minLength: Spacing.m)
                    track
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
            }
        }

        var track: some View {
            let on = configuration.isOn
            return ZStack(alignment: on ? .trailing : .leading) {
                Pill()
                    .fill(on ? Palette.control.color : Palette.surface.color)
                    .overlay(Pill().strokeBorder(on ? Palette.control.color : Palette.controlEdge.color, lineWidth: 1.5))
                Circle()
                    .fill(on ? Palette.onControl.color : Palette.control.color)
                    .frame(width: 14, height: 14)
                    .padding(3)
            }
            .frame(width: 34, height: 20)
            .opacity(isEnabled ? 1 : 0.4)
            .modifier(FocusRing(radius: 10))
        }
    }
}

// MARK: - Buttons

public enum ButtonKind: Sendable {
    /// One per screen: a solid ink pill.
    case primary
    /// An outlined pill.
    case secondary
    /// Text and glyph only, for rows (Remove).
    case quiet
}

public struct SVButtonStyle: ButtonStyle {
    let kind: ButtonKind

    public init(_ kind: ButtonKind = .secondary) {
        self.kind = kind
    }

    public func makeBody(configuration: Configuration) -> some View {
        StyledButton(kind: kind, configuration: configuration)
    }

    struct StyledButton: View {
        let kind: ButtonKind
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .svFont(.body, .medium)
                .lineLimit(1)
                .foregroundStyle(foreground)
                .padding(.horizontal, kind == .quiet ? Spacing.xs : Spacing.m + 2)
                .frame(minHeight: 28)
                .background {
                    switch kind {
                    case .primary:
                        Pill().fill(Palette.control.color)
                    case .secondary:
                        Pill()
                            .fill(Palette.surface.color)
                            .overlay(Pill().strokeBorder(Palette.controlEdge.color, lineWidth: 1))
                    case .quiet:
                        EmptyView()
                    }
                }
                .opacity(isEnabled ? (configuration.isPressed ? 0.72 : 1) : 0.45)
                .contentShape(Pill())
                .modifier(FocusRing(radius: 14))
        }

        var foreground: Color {
            switch kind {
            case .primary: Palette.onControl.color
            case .secondary: Palette.ink.color
            case .quiet: Palette.mark.color
            }
        }
    }
}

// MARK: - Segmented

/// Two to four side-by-side options: an outlined track with the chosen one filled in ink.
public struct SegmentedPicker<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    let label: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    public init(_ label: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.label = label
        _selection = selection
        self.options = options.map { (value: $0.0, title: $0.1) }
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let chosen = option.value == selection
                Button {
                    withAnimation(Motion.animation(Motion.control, reduceMotion: reduceMotion)) { selection = option.value }
                } label: {
                    Text(option.title)
                        .svFont(.label, chosen ? .semibold : .medium)
                        .foregroundStyle(chosen ? Palette.onControl.color : Palette.ink.color)
                        .padding(.horizontal, Spacing.m)
                        .frame(minHeight: 24)
                        .background {
                            if chosen {
                                Pill().fill(Palette.control.color)
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                        .contentShape(Pill())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .modifier(FocusRing(radius: 12))
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Pill().strokeBorder(Palette.controlEdge.color, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

// MARK: - Key caps

public enum KeyCapTone: Sendable {
    /// On the graphite switcher sheet.
    case sheet
    /// On paper (Settings, onboarding).
    case paper
}

/// One key, as it's printed on the keyboard.
public struct KeyCap: View {
    let label: String
    let tone: KeyCapTone
    let style: TypeStyle

    public init(_ label: String, tone: KeyCapTone = .paper, style: TypeStyle = .caption) {
        self.label = label
        self.tone = tone
        self.style = style
    }

    public var body: some View {
        Text(label)
            .svFont(style, .semibold)
            .foregroundStyle(tone == .sheet ? Palette.sheetInk.color : Palette.ink.color)
            .padding(.horizontal, style.size * 0.45)
            .frame(minWidth: style.size * 1.75, minHeight: style.size * 1.75)
            .background(
                RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
                    .fill(tone == .sheet ? Palette.sheetChip.color : Palette.surface.color)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
                    .strokeBorder(tone == .sheet ? Palette.sheetChipEdge.color : Palette.controlEdge.color, lineWidth: 1)
            )
            .accessibilityHidden(true)
    }
}

/// Key caps for a whole shortcut: ⌥ Tab.
public struct KeyCapRow: View {
    let caps: [String]
    let tone: KeyCapTone
    let style: TypeStyle

    public init(_ caps: [String], tone: KeyCapTone = .paper, style: TypeStyle = .caption) {
        self.caps = caps
        self.tone = tone
        self.style = style
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(caps.enumerated()), id: \.offset) { _, cap in KeyCap(cap, tone: tone, style: style) }
        }
    }
}

// MARK: - Status

/// A permission or feature state: a dot (filled when good, a ring when not) and always a word.
public struct StatusLabel: View {
    public enum State: Sendable, Equatable {
        case good(String)
        case attention(String)
        case neutral(String)
    }

    let state: State

    public init(_ state: State) { self.state = state }

    public var body: some View {
        HStack(spacing: 6) {
            switch state {
            case .good:
                Circle().fill(Palette.positive.color).frame(width: 8, height: 8)
            case .attention:
                Circle().strokeBorder(Palette.caution.color, lineWidth: 2).frame(width: 9, height: 9)
            case .neutral:
                Circle().strokeBorder(Palette.ink3.color, lineWidth: 1.5).frame(width: 9, height: 9)
            }
            Text(text)
                .svFont(.label, .semibold)
                .foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }

    var text: String {
        switch state {
        case let .good(text), let .attention(text), let .neutral(text): text
        }
    }

    var color: Color {
        switch state {
        case .good: Palette.positive.color
        case .attention: Palette.caution.color
        case .neutral: Palette.ink2.color
        }
    }
}

// MARK: - Groups and rows

/// A group of rows on `surface`, with hairlines between rows.
public struct Card<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Palette.surface.color))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(Palette.rule.color, lineWidth: 1))
    }
}

/// A hairline between rows in a card.
public struct RowRule: View {
    public init() {}

    public var body: some View {
        Rectangle().fill(Palette.rule.color).frame(height: 1).padding(.leading, Spacing.l)
    }
}

/// A Settings row: title and a short detail on the left, the control on the right.
public struct SettingRow<Control: View>: View {
    let title: String
    let detail: String?
    let control: Control

    public init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).svFont(.body, .medium).foregroundStyle(Palette.ink.color)
                if let detail {
                    Text(detail).svFont(.label).foregroundStyle(Palette.ink2.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: Spacing.m)
            control
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.m)
        .accessibilityElement(children: .contain)
    }
}

/// A row whose whole width is the switch (so clicking the words toggles it too).
public struct SwitchRow: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool

    public init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).svFont(.body, .medium).foregroundStyle(Palette.ink.color)
                if let detail {
                    Text(detail).svFont(.label).foregroundStyle(Palette.ink2.color)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .toggleStyle(SwitchStyle())
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.m)
    }
}

/// A section title above a card.
public struct GroupTitle: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text)
            .svFont(.label, .semibold)
            .foregroundStyle(Palette.ink2.color)
            .padding(.leading, Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A pill: a rectangle with fully round ends (circular corners; the continuous capsule draws stray ticks at
/// its ends when stroked inside).
public struct Pill: InsettableShape {
    var inset: CGFloat = 0

    public init() {}

    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        return Path(roundedRect: r, cornerRadius: min(r.width, r.height) / 2, style: .circular)
    }

    public func inset(by amount: CGFloat) -> Pill {
        var copy = self
        copy.inset += amount
        return copy
    }
}

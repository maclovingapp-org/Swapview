import AppKit
import SwapviewCore
import SwiftUI

/// The switcher panel: a graphite contact sheet with every window as an evenly spaced frame and a caption
/// strip (icon, title, app). The chosen frame has a thick paper-white border.
public struct ContactSheetView: View {
    let model: SheetModel

    public init(model: SheetModel) {
        self.model = model
    }

    public var body: some View {
        let metrics = model.metrics
        VStack(spacing: 0) {
            SheetHeader(model: model)
                .frame(height: metrics.headerHeight)
            Group {
                if let message = model.message {
                    SheetMessageView(message: message, action: model.onMessageAction)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    SheetGrid(model: model)
                        .frame(width: model.layout.viewportSize.width, height: model.layout.viewportSize.height)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, metrics.verticalPadding)
            SheetFooter(model: model)
                .frame(height: metrics.footerHeight)
        }
        .padding(.horizontal, metrics.horizontalPadding)
        .frame(width: model.layout.panelSize.width, height: model.layout.panelSize.height)
        .background(RoundedRectangle(cornerRadius: Radius.panel, style: .continuous).fill(Palette.sheet.color))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                .strokeBorder(Palette.sheetEdge.color, lineWidth: Stroke.hairline)
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.panel, style: .continuous))
        .environment(\.swapviewTextScale, model.textScale)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Swapview, \(model.scopeTitle)")
    }
}

// MARK: - Edge strips

struct SheetHeader: View {
    let model: SheetModel

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            if model.state.query.isEmpty {
                Text(model.scopeTitle)
                    .svFont(.label, .semibold)
                    .foregroundStyle(Palette.sheetInk.color)
            } else {
                Text("Filter")
                    .svFont(.label, .semibold)
                    .foregroundStyle(Palette.sheetMark.color)
                HStack(spacing: 1) {
                    Text(model.state.query)
                        .svFont(.emphasis, .medium)
                        .foregroundStyle(Palette.sheetInk.color)
                        .lineLimit(1)
                        .truncationMode(.head)
                    Rectangle()
                        .fill(Palette.sheetMark.color)
                        .frame(width: 2, height: TypeStyle.emphasis.size * model.textScale + 2)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Filter: \(model.state.query)")
            }
            Spacer(minLength: Spacing.m)
            if let notice = model.notice {
                Text(notice)
                    .svFont(.caption, .medium)
                    .foregroundStyle(Palette.sheetMark.color)
                    .lineLimit(1)
            } else if model.message == nil || model.message == .noMatches(query: model.state.query) {
                Text(model.countText)
                    .svFont(.caption, .medium, tabular: true)
                    .foregroundStyle(Palette.sheetInk2.color)
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 2)
    }
}

struct SheetFooter: View {
    let model: SheetModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            hints(compact: false)
            hints(compact: true)
        }
        .frame(maxHeight: .infinity, alignment: .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityHint)
    }

    private var latched: Bool { model.state.mode == .latched }

    @ViewBuilder
    private func hints(compact: Bool) -> some View {
        HStack(spacing: compact ? Spacing.s : Spacing.m + 2) {
            if model.message == nil || model.message == .noMatches(query: model.state.query) {
                ForEach(WindowAction.displayOrder, id: \.self) { action in
                    Hint(key: (latched ? "⌘" : "") + action.key, label: compact ? nil : action.title)
                }
                if !latched {
                    Hint(key: "Space", label: compact ? nil : "Filter")
                }
            }
            Spacer(minLength: Spacing.s)
            if latched {
                Hint(key: "↩", label: "Switch")
            }
            Hint(key: "Esc", label: latched && !model.state.query.isEmpty ? "Clear" : "Cancel")
        }
    }

    private var accessibilityHint: String {
        if latched {
            "Return switches. Command-Q quits, Command-W closes, Command-M minimizes, Command-H hides. Escape cancels."
        } else {
            "Let go to switch. Q quits, W closes, M minimizes, H hides. Type to filter. Escape cancels."
        }
    }

    struct Hint: View {
        let key: String
        let label: String?

        var body: some View {
            HStack(spacing: 5) {
                KeyCap(key, tone: .sheet, style: .micro)
                if let label {
                    Text(label)
                        .svFont(.caption, .medium)
                        .foregroundStyle(Palette.sheetInk3.color)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
    }
}

extension WindowAction {
    /// The order the key hints show them.
    static let displayOrder: [WindowAction] = [.quit, .close, .minimize, .hide]
}

// MARK: - Grid

struct SheetGrid: View {
    let model: SheetModel

    var body: some View {
        let layout = model.layout
        let grid = ZStack(alignment: .topLeading) {
            ForEach(Array(model.state.visible.enumerated()), id: \.element.id) { index, entry in
                let rect = layout.rect(of: index)
                FrameTile(
                    entry: entry, number: index + 1, layout: layout,
                    isSelected: entry.id == model.state.selectedID, isHovered: entry.id == model.hoveredID,
                    showsPictures: model.showsPictures, picture: model.pictures[entry.id], icon: model.icons[entry.pid],
                    onHover: model.onHover, onClick: model.onClick
                )
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .id(entry.id)
            }
        }
        .frame(width: layout.gridSize.width, height: layout.gridSize.height, alignment: .topLeading)

        if layout.scrolls {
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    grid.padding(.vertical, Stroke.selectionOffset + Stroke.selection)
                }
                .scrollIndicators(.never)
                .padding(.vertical, -(Stroke.selectionOffset + Stroke.selection))
                .onChange(of: model.state.selectedID, initial: true) { _, id in
                    guard let id else { return }
                    proxy.scrollTo(id)
                }
            }
        } else {
            grid
        }
    }
}

/// One window: the picture (or its icon and shape) in a dark well, and a caption strip.
struct FrameTile: View {
    let entry: WindowEntry
    let number: Int
    let layout: SheetLayout
    let isSelected: Bool
    let isHovered: Bool
    let showsPictures: Bool
    let picture: CGImage?
    let icon: NSImage?
    let onHover: (WindowNumber) -> Void
    let onClick: (WindowNumber) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            well
                .frame(width: layout.frameWidth, height: layout.pictureHeight)
            caption
                .frame(width: layout.frameWidth, height: layout.captionHeight)
        }
        .overlay { border }
        .contentShape(Rectangle())
        .onHover { inside in if inside { onHover(entry.id) } }
        .onTapGesture { onClick(entry.id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilityDescription)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { onClick(entry.id) }
    }

    @ViewBuilder
    private var border: some View {
        let outset = Stroke.selectionOffset + Stroke.selection / 2
        if isSelected {
            RoundedRectangle(cornerRadius: Radius.selection, style: .continuous)
                .inset(by: -outset)
                .stroke(Palette.selection.color, lineWidth: Stroke.selection)
        } else if isHovered {
            RoundedRectangle(cornerRadius: Radius.selection, style: .continuous)
                .inset(by: -outset)
                .stroke(Palette.hover.color, lineWidth: Stroke.hairline)
        }
    }

    private var well: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.frame, style: .continuous)
                .fill(Palette.well.color)
            if showsPictures, let picture {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .padding(Spacing.s)
                    .transition(reduceMotion ? .identity : .opacity.animation(.easeOut(duration: Motion.develop)))
            } else {
                Silhouette(entry: entry, icon: icon, pictureHeight: layout.pictureHeight)
                    .padding(Spacing.s + 4)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Radius.frame, style: .continuous)
                .strokeBorder(Palette.wellEdge.color, lineWidth: Stroke.hairline)
        )
        .opacity(entry.placement == .visible ? 1 : 0.78)
    }

    private var caption: some View {
        HStack(alignment: .center, spacing: Spacing.s - 1) {
            AppIconView(icon: icon, size: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.displayTitle)
                    .svFont(.label, .medium)
                    .foregroundStyle(Palette.sheetInk.color)
                    .lineLimit(1)
                    .truncationMode(.tail)
                HStack(spacing: 5) {
                    Text(entry.appName)
                        .svFont(.caption)
                        .foregroundStyle(Palette.sheetInk2.color)
                        .lineLimit(1)
                    if let tag = entry.placementLabel {
                        Text(tag)
                            .svFont(.micro, .semibold)
                            .foregroundStyle(Palette.sheetInk2.color)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous).fill(Palette.sheetChip.color))
                    }
                }
            }
            Spacer(minLength: 2)
            Text(String(format: "%02d", number))
                .svFont(.micro, .medium, tabular: true)
                .foregroundStyle(Palette.sheetInk3.color)
        }
        .padding(.top, 2)
    }
}

/// Without a picture: the window's own proportions as an outline, with its app icon inside. Honest about what
/// Swapview knows (size and app), and still tells two windows of one app apart by shape.
struct Silhouette: View {
    let entry: WindowEntry
    let icon: NSImage?
    let pictureHeight: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let box = proxy.size
            let aspect = entry.frame.height > 0 ? entry.frame.width / entry.frame.height : 1.6
            let fitted: CGSize = {
                let width = min(box.width, box.height * aspect)
                return CGSize(width: width, height: width / aspect)
            }()
            ZStack {
                // The window's outline with its title bar, at the window's own proportions.
                RoundedRectangle(cornerRadius: Radius.frame + 1, style: .continuous)
                    .strokeBorder(Palette.sheetInk3.color.opacity(0.5), lineWidth: 1)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(Palette.sheetInk3.color.opacity(0.32))
                            .frame(height: 1)
                            .padding(.top, max(8, fitted.height * 0.09))
                    }
                    .frame(width: fitted.width, height: fitted.height)
                AppIconView(icon: icon, size: min(52, max(24, pictureHeight * 0.36)))
            }
            .frame(width: box.width, height: box.height)
        }
    }
}

struct AppIconView: View {
    let icon: NSImage?
    let size: CGFloat

    var body: some View {
        Group {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high)
            } else {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .strokeBorder(Palette.sheetInk3.color, lineWidth: 1)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Messages

struct SheetMessageView: View {
    let message: SheetMessage
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.l) {
            GlyphView(glyph, size: 22)
                .foregroundStyle(Palette.sheetMark.color)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(message.title)
                    .svFont(.title, .semibold)
                    .foregroundStyle(Palette.sheetInk.color)
                Text(message.detail)
                    .svFont(.body)
                    .foregroundStyle(Palette.sheetInk2.color)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 400, alignment: .leading)
                if let title = message.actionTitle {
                    Button(title, action: action)
                        .buttonStyle(SheetButtonStyle())
                        .padding(.top, Spacing.xs)
                }
            }
        }
        .padding(.top, Spacing.s)
        .accessibilityElement(children: .contain)
    }

    var glyph: Glyph {
        switch message {
        case .needsAccessibility: .lock
        case .noWindows: .sheet
        case .noMatches: .search
        }
    }
}

/// A paper-white pill on the graphite sheet.
public struct SheetButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .svFont(.body, .semibold)
            .foregroundStyle(Palette.sheet.color)
            .padding(.horizontal, Spacing.m + 2)
            .frame(minHeight: 28)
            .background(Pill().fill(Palette.selection.color))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Pill())
    }
}

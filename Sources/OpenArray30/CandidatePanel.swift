import AppKit
import ArrayCore

/// 跟著游標的候選字視窗。整個輸入法共用一個。
final class CandidatePanel {
    static let shared = CandidatePanel()

    /// 只有提示文字、沒有候選字時，視窗停留的秒數。
    private static let hintDuration: TimeInterval = 5

    var onSelect: ((Int) -> Void)? {
        get { view.onSelect }
        set { view.onSelect = newValue }
    }

    private let view = CandidateView()
    private let window: NSPanel
    private var hideTimer: Timer?

    private init() {
        window = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        window.level = NSWindow.Level(Int(CGWindowLevelForKey(.popUpMenuWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.contentView = view
    }

    /// - Parameter caret: 游標所在行的範圍（螢幕座標）。
    func show(_ panel: Panel, caret: NSRect) {
        hideTimer?.invalidate()
        view.fontSize = CGFloat(Preferences.fontSize)
        view.panel = panel
        let size = view.fittingSize
        window.setFrame(NSRect(origin: origin(for: size, caret: caret), size: size), display: true)
        window.invalidateShadow()
        window.orderFrontRegardless()

        if panel.candidates.isEmpty {
            hideTimer = Timer.scheduledTimer(
                withTimeInterval: Self.hintDuration, repeats: false
            ) { [weak self] _ in self?.hide() }
        }
    }

    func hide() {
        hideTimer?.invalidate()
        window.orderOut(nil)
    }

    /// 優先放在游標下方，放不下就移到上方，並保持在螢幕範圍內。
    private func origin(for size: NSSize, caret: NSRect) -> NSPoint {
        let gap: CGFloat = 4
        let screen =
            NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(caret.origin) }
            ?? NSScreen.main
        var point = NSPoint(x: caret.minX, y: caret.minY - gap - size.height)
        guard let area = screen?.visibleFrame else { return point }
        if point.y < area.minY { point.y = caret.maxY + gap }
        point.y = max(area.minY, min(point.y, area.maxY - size.height))
        point.x = max(area.minX, min(point.x, area.maxX - size.width))
        return point
    }
}

/// 直排候選字：選字鍵、字、行列字根。
final class CandidateView: NSView {
    var onSelect: ((Int) -> Void)?
    var fontSize: CGFloat = 18
    var panel = Panel() {
        didSet { needsDisplay = true }
    }

    private let padding: CGFloat = 8
    private let columnGap: CGFloat = 10

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private struct Row {
        var label: NSAttributedString
        var text: NSAttributedString
        var annotation: NSAttributedString
    }

    private struct Layout {
        var header: NSAttributedString?
        var footer: NSAttributedString?
        var rows: [Row] = []
        var labelWidth: CGFloat = 0
        var textWidth: CGFloat = 0
        var headerHeight: CGFloat = 0
        var rowHeight: CGFloat = 0
        var size = NSSize.zero
    }

    private var smallFontSize: CGFloat { max(11, fontSize * 0.72) }

    private func string(_ text: String, size: CGFloat, color: NSColor) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: [
                // 等寬數字讓各列的選字鍵與字根對齊。
                .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular),
                .foregroundColor: color,
            ])
    }

    private func makeLayout() -> Layout {
        var layout = Layout()
        layout.rows = zip(panel.candidates, panel.keyLabels).enumerated().map { index, item in
            let selected = index == panel.highlighted
            let main: NSColor = selected ? .alternateSelectedControlTextColor : .labelColor
            let minor: NSColor = selected ? main : .secondaryLabelColor
            return Row(
                label: string(item.1, size: smallFontSize, color: minor),
                text: string(item.0.text, size: fontSize, color: main),
                annotation: string(item.0.annotation ?? "", size: smallFontSize, color: minor))
        }
        layout.labelWidth = layout.rows.map { ceil($0.label.size().width) }.max() ?? 0
        layout.textWidth = layout.rows.map { ceil($0.text.size().width) }.max() ?? 0
        let annotationWidth = layout.rows.map { ceil($0.annotation.size().width) }.max() ?? 0
        layout.rowHeight = layout.rows.map { ceil($0.text.size().height) + 4 }.max() ?? 0

        var width = layout.labelWidth + columnGap + layout.textWidth
        if annotationWidth > 0 { width += columnGap + annotationWidth }
        if layout.rows.isEmpty { width = 0 }
        var height = CGFloat(layout.rows.count) * layout.rowHeight + padding

        if let header = panel.header {
            let text = string(header, size: smallFontSize, color: .labelColor)
            layout.header = text
            layout.headerHeight = ceil(text.size().height) + padding / 2
            width = max(width, ceil(text.size().width))
            height += layout.headerHeight
        }
        if panel.pageCount > 1 {
            let text = string(
                "\(panel.page + 1) / \(panel.pageCount)", size: smallFontSize,
                color: .secondaryLabelColor)
            layout.footer = text
            width = max(width, ceil(text.size().width))
            height += ceil(text.size().height)
        }
        layout.size = NSSize(width: width + padding * 2, height: height)
        return layout
    }

    override var fittingSize: NSSize { makeLayout().size }

    private func rowRect(_ index: Int, in layout: Layout) -> NSRect {
        NSRect(
            x: 0, y: padding / 2 + layout.headerHeight + CGFloat(index) * layout.rowHeight,
            width: bounds.width, height: layout.rowHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        let layout = makeLayout()
        let frame = NSBezierPath(
            roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 7, yRadius: 7)
        NSColor.windowBackgroundColor.setFill()
        frame.fill()
        NSColor.separatorColor.setStroke()
        frame.stroke()

        layout.header?.draw(at: NSPoint(x: padding, y: padding / 2))
        if layout.header != nil, !layout.rows.isEmpty {
            NSColor.separatorColor.setFill()
            NSRect(x: padding, y: layout.headerHeight + 1, width: bounds.width - padding * 2, height: 1)
                .fill(using: .sourceOver)
        }

        for (index, row) in layout.rows.enumerated() {
            let rect = rowRect(index, in: layout)
            if index == panel.highlighted {
                NSColor.selectedContentBackgroundColor.setFill()
                NSBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 0), xRadius: 4, yRadius: 4).fill()
            }
            func draw(_ text: NSAttributedString, x: CGFloat) {
                text.draw(at: NSPoint(x: x, y: rect.midY - text.size().height / 2))
            }
            draw(row.label, x: padding)
            draw(row.text, x: padding + layout.labelWidth + columnGap)
            draw(
                row.annotation,
                x: padding + layout.labelWidth + columnGap + layout.textWidth + columnGap)
        }

        if let footer = layout.footer {
            let size = footer.size()
            footer.draw(
                at: NSPoint(
                    x: bounds.width - padding - size.width,
                    y: bounds.height - padding / 2 - size.height))
        }
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let layout = makeLayout()
        if let index = layout.rows.indices.first(where: { rowRect($0, in: layout).contains(point) }) {
            onSelect?(index)
        }
    }
}

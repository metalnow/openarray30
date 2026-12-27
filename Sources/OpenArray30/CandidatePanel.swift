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
        view.isHorizontal = Preferences.sessionOptions.horizontalCandidates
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

/// 候選字清單：選字鍵、字、行列字根。
/// 直列時字根在字的右邊；橫列時在字的下面，太寬就換行。
final class CandidateView: NSView {
    var onSelect: ((Int) -> Void)?
    var fontSize: CGFloat = 18
    var isHorizontal = false {
        didSet { needsDisplay = true }
    }
    var panel = Panel() {
        didSet { needsDisplay = true }
    }

    private static let maximumRowWidth: CGFloat = 720
    private let padding: CGFloat = 8

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private struct PlacedText {
        var string: NSAttributedString
        var origin: NSPoint
    }

    private struct Cell {
        var frame: NSRect
        var texts: [PlacedText]
    }

    private struct Layout {
        var header: PlacedText?
        var separatorY: CGFloat?
        var cells: [Cell] = []
        var footer: PlacedText?
        var size = NSSize.zero
    }

    private struct Item {
        var label: NSAttributedString
        var text: NSAttributedString
        var annotation: NSAttributedString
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

    private func makeItems() -> [Item] {
        zip(panel.candidates, panel.keyLabels).enumerated().map { index, item in
            let selected = index == panel.highlighted
            let main: NSColor = selected ? .alternateSelectedControlTextColor : .labelColor
            let minor: NSColor = selected ? main : .secondaryLabelColor
            return Item(
                label: string(item.1, size: smallFontSize, color: minor),
                text: string(item.0.text, size: fontSize, color: main),
                annotation: string(item.0.annotation ?? "", size: smallFontSize, color: minor))
        }
    }

    private func makeLayout() -> Layout {
        var layout = Layout()
        var y = padding / 2
        var width: CGFloat = 0

        if let header = panel.header {
            let text = string(header, size: smallFontSize, color: .labelColor)
            layout.header = PlacedText(string: text, origin: NSPoint(x: padding, y: y))
            width = text.width
            y += text.height + padding / 2
            if !panel.candidates.isEmpty { layout.separatorY = y - 3 }
        }

        let items = makeItems()
        if !items.isEmpty {
            let list = isHorizontal ? rows(of: items, top: y) : column(of: items, top: y)
            layout.cells = list.cells
            width = max(width, list.width)
            y = layout.cells.map(\.frame.maxY).max() ?? y
        }

        if panel.pageCount > 1 {
            let text = string(
                "\(panel.page + 1) / \(panel.pageCount)", size: smallFontSize,
                color: .secondaryLabelColor)
            width = max(width, text.width)
            layout.footer = PlacedText(
                string: text, origin: NSPoint(x: padding + width - text.width, y: y))
            y += text.height
        }

        layout.size = NSSize(width: width + padding * 2, height: y + padding / 2)
        if !isHorizontal {
            // 直列時，反白與可點選的範圍是整列。
            for index in layout.cells.indices {
                layout.cells[index].frame.size.width = layout.size.width - padding
            }
        }
        return layout
    }

    private func column(of items: [Item], top: CGFloat) -> (cells: [Cell], width: CGFloat) {
        let gap: CGFloat = 10
        let labelWidth = items.map(\.label.width).max() ?? 0
        let textWidth = items.map(\.text.width).max() ?? 0
        let annotationWidth = items.map(\.annotation.width).max() ?? 0
        let height = (items.map(\.text.height).max() ?? 0) + 4

        let textX = padding + labelWidth + gap
        let annotationX = textX + textWidth + gap
        let cells = items.enumerated().map { index, item in
            let frame = NSRect(
                x: padding / 2, y: top + CGFloat(index) * height, width: 0, height: height)
            func place(_ string: NSAttributedString, x: CGFloat) -> PlacedText {
                PlacedText(
                    string: string, origin: NSPoint(x: x, y: frame.midY - string.height / 2))
            }
            return Cell(
                frame: frame,
                texts: [
                    place(item.label, x: padding), place(item.text, x: textX),
                    place(item.annotation, x: annotationX),
                ])
        }
        let width = labelWidth + gap + textWidth + (annotationWidth > 0 ? gap + annotationWidth : 0)
        return (cells, width)
    }

    private func rows(of items: [Item], top: CGFloat) -> (cells: [Cell], width: CGFloat) {
        let gap: CGFloat = 5
        let inset: CGFloat = 6
        let hasAnnotations = items.contains { $0.annotation.length > 0 }
        let textHeight = items.map(\.text.height).max() ?? 0
        let annotationHeight = hasAnnotations ? items.map(\.annotation.height).max() ?? 0 : 0
        let height = textHeight + annotationHeight + 6

        let widths = items.map {
            max($0.label.width + gap + $0.text.width, $0.annotation.width) + inset * 2
        }
        let flow = FlowLayout.arrange(
            widths: widths.map(Double.init), maximumWidth: Double(Self.maximumRowWidth))

        let cells = items.indices.map { index in
            let item = items[index]
            let position = flow.positions[index]
            let frame = NSRect(
                x: padding + CGFloat(position.x), y: top + CGFloat(position.line) * height,
                width: widths[index], height: height)
            let x = frame.minX + inset
            let middle = frame.minY + 3 + textHeight / 2
            return Cell(
                frame: frame,
                texts: [
                    PlacedText(
                        string: item.label, origin: NSPoint(x: x, y: middle - item.label.height / 2)),
                    PlacedText(
                        string: item.text,
                        origin: NSPoint(
                            x: x + item.label.width + gap, y: middle - item.text.height / 2)),
                    PlacedText(
                        string: item.annotation,
                        origin: NSPoint(x: x, y: frame.minY + 3 + textHeight)),
                ])
        }
        return (cells, CGFloat(flow.width))
    }

    override var fittingSize: NSSize { makeLayout().size }

    override func draw(_ dirtyRect: NSRect) {
        let layout = makeLayout()
        let frame = NSBezierPath(
            roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 7, yRadius: 7)
        NSColor.windowBackgroundColor.setFill()
        frame.fill()
        NSColor.separatorColor.setStroke()
        frame.stroke()

        if let y = layout.separatorY {
            NSColor.separatorColor.setFill()
            NSRect(x: padding, y: y, width: bounds.width - padding * 2, height: 1)
                .fill(using: .sourceOver)
        }
        for (index, cell) in layout.cells.enumerated() {
            if index == panel.highlighted {
                NSColor.selectedContentBackgroundColor.setFill()
                NSBezierPath(roundedRect: cell.frame, xRadius: 4, yRadius: 4).fill()
            }
            for text in cell.texts { text.string.draw(at: text.origin) }
        }
        for text in [layout.header, layout.footer].compactMap({ $0 }) {
            text.string.draw(at: text.origin)
        }
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let index = makeLayout().cells.firstIndex(where: { $0.frame.contains(point) }) {
            onSelect?(index)
        }
    }
}

extension NSAttributedString {
    fileprivate var width: CGFloat { ceil(size().width) }
    fileprivate var height: CGFloat { ceil(size().height) }
}

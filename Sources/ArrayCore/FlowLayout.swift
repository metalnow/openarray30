/// 由左到右排列等高的格子，放不下就換行。候選字橫列時使用。
public enum FlowLayout {
    public struct Position: Equatable {
        public var x: Double
        public var line: Int
    }

    /// - Returns: 每個格子的位置，以及最寬一行的寬度。
    public static func arrange(widths: [Double], maximumWidth: Double) -> (
        positions: [Position], width: Double
    ) {
        var positions: [Position] = []
        var x = 0.0
        var line = 0
        var widest = 0.0
        for width in widths {
            // 單一格子就超寬時仍獨占一行，不會留下空行。
            if x > 0, x + width > maximumWidth {
                x = 0
                line += 1
            }
            positions.append(Position(x: x, line: line))
            x += width
            widest = max(widest, x)
        }
        return (positions, widest)
    }
}

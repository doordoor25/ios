import SwiftUI

enum Theme {
    static let accent = Color(red: 0.18, green: 0.55, blue: 1.0)
    static let accentLight = Color(red: 0.35, green: 0.78, blue: 1.0)
    static let mint = Color(red: 0.31, green: 0.82, blue: 0.77)
    static let glassTop = Color(red: 0.06, green: 0.12, blue: 0.18, opacity: 0.90)
    static let glassBottom = Color(red: 0.03, green: 0.07, blue: 0.11, opacity: 0.94)
    static let divider = Color(red: 0.24, green: 0.55, blue: 0.72, opacity: 0.35)
    static let textMain = Color.white
    static let textSub = Color(red: 0.68, green: 0.80, blue: 0.88)
    static let textMuted = Color(red: 0.48, green: 0.62, blue: 0.72)

    static let timePositions: [String] = ["右上角", "右下角", "左上角", "左下角", "上居中", "下居中"]
    static let aspectLabels: [(Int, String)] = [(0, "默认"), (1, "16:9"), (2, "4:3"), (3, "填充"), (5, "裁剪")]
    static let timeoutLabels: [(Int, String)] = [(5, "5 秒后换源"), (8, "8 秒后换源"), (12, "12 秒后换源"), (0, "关闭自动换源")]
}

extension View {
    func glassBackground(cornerRadius: CGFloat = 14, opacity: Double = 1.0) -> some View {
        self.background(
            LinearGradient(colors: [Theme.glassTop, Theme.glassBottom], startPoint: .top, endPoint: .bottom)
                .opacity(opacity)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Theme.divider, lineWidth: 1)
        )
        .cornerRadius(cornerRadius)
    }

    func glassCard(cornerRadius: CGFloat = 10) -> some View {
        self.background(
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.19, blue: 0.27, opacity: 0.92),
                         Color(red: 0.05, green: 0.10, blue: 0.16, opacity: 0.92)],
                startPoint: .leading, endPoint: .trailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Theme.divider, lineWidth: 1)
        )
        .cornerRadius(cornerRadius)
    }
}

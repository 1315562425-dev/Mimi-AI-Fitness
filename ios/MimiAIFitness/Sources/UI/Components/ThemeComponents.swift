import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

enum MimiTheme {
    // MARK: - Surface & Background Tokens
    static let pageBackground = Color(hex: 0xF4F6F9)
    static let cardBackground = Color(hex: 0xFFFFFF)
    static let hairlineDivider = Color.black.opacity(0.06)
    static let cardShadowColor = Color.black.opacity(0.04)

    // MARK: - Hero Dark Obsidian Tokens
    static let heroStart = Color(hex: 0x111827)
    static let heroEnd = Color(hex: 0x1F2937)
    static let heroGradient = LinearGradient(
        colors: [heroStart, heroEnd],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - Semantic Domain Colors
    static let trainingOrange = Color(hex: 0xFF5E3A)
    static let nutritionGreen = Color(hex: 0x10B981)
    static let bodyBlue = Color(hex: 0x2563EB)
    static let aiIndigo = Color(hex: 0x6366F1)
    static let warningAmber = Color(hex: 0xF59E0B)

    // MARK: - Legacy Aliases (Preserved for compatibility)
    static let accentCyan = bodyBlue
    static let accentEmerald = nutritionGreen
    static let accentAmber = warningAmber
    static let accentCoral = trainingOrange
    static let accentViolet = aiIndigo

    // MARK: - Layout & Typography Tokens
    static let cardCornerRadius: CGFloat = 20
    static let cardPadding: CGFloat = 18
    static let cardSpacing: CGFloat = 14

    static let pageTitleFont: Font = .system(size: 28, weight: .bold)
    static let pageTitleTracking: CGFloat = -0.5
    static let metricNumberFont: Font = .system(.title2, design: .rounded).weight(.bold)
    static let metricUnitFont: Font = .system(size: 13, weight: .medium)
}

struct TechCard<Content: View>: View {
    let title: String?
    let subtitle: String?
    let content: Content

    init(title: String? = nil, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(MimiTheme.heroStart)
                    Spacer()
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            content
        }
        .padding(MimiTheme.cardPadding)
        .background(MimiTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCornerRadius, style: .continuous))
        .shadow(color: MimiTheme.cardShadowColor, radius: 12, x: 0, y: 4)
    }
}

struct MetricNumberDisplay: View {
    let valueText: String
    let unitText: String?
    var font: Font = MimiTheme.metricNumberFont
    var valueColor: Color = MimiTheme.heroStart

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(valueText)
                .font(font)
                .monospacedDigit()
                .foregroundStyle(valueText == "--" ? Color.secondary.opacity(0.6) : valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if let unitText, !unitText.isEmpty, valueText != "--" {
                Text(unitText)
                    .font(MimiTheme.metricUnitFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

struct RingProgressView: View {
    let progress: Double
    let lineWidth: CGFloat
    let color: Color
    var trackColor: Color? = nil

    private var clampedProgress: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor ?? color.opacity(0.14), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.55, dampingFraction: 0.82), value: clampedProgress)
        }
    }
}

struct MiniSparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            if values.count >= 2,
               let minVal = values.min(),
               let maxVal = values.max() {
                let range = max(maxVal - minVal, 0.0001)
                let stepX = geo.size.width / CGFloat(values.count - 1)

                Path { path in
                    for (index, val) in values.enumerated() {
                        let x = CGFloat(index) * stepX
                        let normalizedY = (val - minVal) / range
                        let y = geo.size.height - CGFloat(normalizedY) * (geo.size.height - 4) - 2
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }
}

struct DeltaBadgeView: View {
    let delta: Double
    let decimalPlaces: Int

    private var isPositive: Bool { delta > 0.0001 }
    private var isNegative: Bool { delta < -0.0001 }

    private var badgeColor: Color {
        if isPositive { return MimiTheme.trainingOrange }
        if isNegative { return MimiTheme.nutritionGreen }
        return .secondary
    }

    private var formattedDelta: String {
        let sign = isPositive ? "+" : ""
        return "\(sign)\(String(format: "%.\(decimalPlaces)f", delta))"
    }

    var body: some View {
        HStack(spacing: 2) {
            if isPositive || isNegative {
                Image(systemName: isPositive ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 8, weight: .bold))
            }
            Text(formattedDelta)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(badgeColor.opacity(0.12))
        .foregroundStyle(badgeColor)
        .clipShape(Capsule())
    }
}

struct CompactSourcePill: View {
    let sourceName: String
    var accent: Color = MimiTheme.bodyBlue

    private var shortName: String {
        if sourceName.contains("Apple") || sourceName.contains("健康") {
            return "健康"
        } else if sourceName.contains("OCR") || sourceName.contains("识别") {
            return "OCR"
        } else if sourceName.contains("体脂秤") || sourceName.contains("小米") {
            return "体脂秤"
        } else if sourceName.contains("手动") {
            return "手动"
        } else if sourceName.contains("暂无") {
            return "未录入"
        }
        return sourceName
    }

    var body: some View {
        Text(shortName)
            .font(.system(size: 10, weight: .medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                sourceName.contains("暂无")
                    ? Color.black.opacity(0.05)
                    : accent.opacity(0.10)
            )
            .foregroundStyle(
                sourceName.contains("暂无")
                    ? Color.secondary
                    : accent
            )
            .clipShape(Capsule())
            .lineLimit(1)
    }
}

struct MetricTile: View {
    let title: String
    let valueText: String
    let subtitle: String?
    let accent: Color

    init(title: String, valueText: String, subtitle: String? = nil, accent: Color = MimiTheme.accentCyan) {
        self.title = title
        self.valueText = valueText
        self.subtitle = subtitle
        self.accent = accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(valueText)
                .font(MimiTheme.metricNumberFont)
                .monospacedDigit()
                .foregroundStyle(valueText == "--" ? .secondary : MimiTheme.heroStart)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(accent)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(MimiTheme.pageBackground.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SourceBadge: View {
    let sourceName: String
    let isEstimate: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: isEstimate ? "waveform.path.ecg" : "checkmark.seal.fill")
                .font(.caption2)
            Text(isEstimate ? "\(sourceName) · 估算" : sourceName)
                .font(.caption2)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(MimiTheme.bodyBlue.opacity(0.12))
        .foregroundStyle(MimiTheme.bodyBlue)
        .clipShape(Capsule())
    }
}

#if canImport(UIKit)
struct ImagePickerView: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onPicked: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(sourceType) ? sourceType : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePickerView
        init(_ parent: ImagePickerView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onPicked(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
#endif

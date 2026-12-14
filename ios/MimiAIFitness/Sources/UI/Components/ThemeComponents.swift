import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum MimiTheme {
    static let accentCyan = Color(red: 0.0, green: 0.788, blue: 0.945)
    static let accentEmerald = Color(red: 0.12, green: 0.84, blue: 0.58)
    static let accentAmber = Color(red: 1.0, green: 0.68, blue: 0.20)
    static let accentCoral = Color(red: 0.98, green: 0.36, blue: 0.42)
    static let accentViolet = Color(red: 0.56, green: 0.42, blue: 0.98)

    static let cardBackground = Color(UIColor.secondarySystemGroupedBackground)
    static let pageBackground = Color(UIColor.systemGroupedBackground)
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
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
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
        .padding(16)
        .background(MimiTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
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
                .font(.title3.monospacedDigit().bold())
                .foregroundStyle(valueText == "--" ? .secondary : .primary)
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
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        .background(MimiTheme.accentCyan.opacity(0.14))
        .foregroundStyle(MimiTheme.accentCyan)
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

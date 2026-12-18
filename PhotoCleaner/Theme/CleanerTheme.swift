import SwiftUI

enum CleanerTheme {
    static let brandAccent = Color(red: 0.72, green: 0.34, blue: 0.96)
    static let brandIndigo = Color(red: 0.38, green: 0.42, blue: 0.98)
    static let brandEmerald = Color(red: 0.16, green: 0.78, blue: 0.56)
    static let brandAmber = Color(red: 0.96, green: 0.66, blue: 0.18)
    static let brandCoral = Color(red: 0.95, green: 0.34, blue: 0.38)
    static let brandBlue = Color(red: 0.25, green: 0.58, blue: 0.98)

    static let heroGradient = LinearGradient(
        colors: [brandIndigo, brandAccent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let aiGradient = LinearGradient(
        colors: [Color(red: 0.26, green: 0.54, blue: 0.98), brandAccent],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let destructiveGradient = LinearGradient(
        colors: [Color(red: 0.95, green: 0.32, blue: 0.36), Color(red: 0.86, green: 0.18, blue: 0.34)],
        startPoint: .leading,
        endPoint: .trailing
    )
}

struct BadgePill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(color.opacity(0.14), in: Capsule())
    }
}

struct AsyncPhotoThumbnail: View {
    let photo: PhotoItem
    let maxDimension: Int
    let loader: PhotoImageLoader

    @State private var uiImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        Rectangle()
            .fill(Color(.secondarySystemFill))
            .overlay {
                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else if isLoading {
                    ProgressView()
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.tertiary)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: "\(photo.id)-\(maxDimension)") {
                isLoading = true
                uiImage = await loader.loadUIImage(for: photo, maxPixelDimension: maxDimension, allowNetwork: true)
                isLoading = false
            }
    }
}

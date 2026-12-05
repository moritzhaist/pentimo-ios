import SwiftUI

/// Before/after comparison of two photos of a series with a draggable divider.
struct CompareScreen: View {
    let photos: [SeriesPhoto]
    let library: SeriesLibrary
    @State private var before: SeriesPhoto?
    @State private var after: SeriesPhoto?

    var body: some View {
        VStack(spacing: Theme.spacing) {
            if let before, let after {
                BeforeAfterView(before: before, after: after, library: library)
            }
            HStack {
                photoPicker(title: "Before", selection: $before)
                Spacer()
                photoPicker(title: "After", selection: $after)
            }
            .padding(.horizontal)
        }
        .padding(.vertical)
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            before = before ?? photos.first
            after = after ?? photos.last
        }
    }

    private func photoPicker(title: LocalizedStringKey, selection: Binding<SeriesPhoto?>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker(title, selection: selection) {
                ForEach(photos) { photo in
                    Text(photo.capturedAt.formatted(date: .abbreviated, time: .shortened))
                        .tag(Optional(photo))
                }
            }
            .pickerStyle(.menu)
        }
    }
}

/// Two photos on top of each other; dragging the divider reveals more of one or the other.
struct BeforeAfterView: View {
    let before: SeriesPhoto
    let after: SeriesPhoto
    let library: SeriesLibrary
    /// Position of the divider, 0 (all "after") to 1 (all "before").
    @State private var split = 0.5
    @State private var beforeImage: UIImage?
    @State private var afterImage: UIImage?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                image(afterImage)
                image(beforeImage)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: proxy.size.width * split)
                    }
                divider(height: proxy.size.height)
                    .offset(x: proxy.size.width * split - 22)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    split = min(max(value.location.x / proxy.size.width, 0), 1)
                }
            )
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 12))
        .padding(.horizontal)
        .task(id: before.assetIdentifier) { beforeImage = await load(before) }
        .task(id: after.assetIdentifier) { afterImage = await load(after) }
        .accessibilityElement()
        .accessibilityLabel("Before and after")
        .accessibilityValue(Text(split, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: split = min(split + 0.1, 1)
            case .decrement: split = max(split - 0.1, 0)
            @unknown default: break
            }
        }
    }

    private func image(_ image: UIImage?) -> some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private func divider(height: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(.white)
                .frame(width: 2, height: height)
                .shadow(radius: 2)
            Image(systemName: "chevron.left.chevron.right")
                .font(.footnote.weight(.bold))
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .frame(width: 44)
    }

    private func load(_ photo: SeriesPhoto) async -> UIImage? {
        await library.image(for: photo.assetIdentifier, targetSize: CGSize(width: 2000, height: 2000))
    }
}

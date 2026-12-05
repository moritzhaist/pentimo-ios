import SwiftUI

extension View {
    /// Shows once, for a few seconds, how many photos were removed from series because they were
    /// deleted in the Photos app.
    func removedPhotosNotice(library: SeriesLibrary) -> some View {
        modifier(RemovedPhotosNotice(library: library))
    }
}

private struct RemovedPhotosNotice: ViewModifier {
    let library: SeriesLibrary

    func body(content: Content) -> some View {
        let count = library.removedPhotoCount
        content
            .overlay(alignment: .bottom) {
                if count > 0 {
                    Label {
                        Text("\(count) photos deleted in the Photos app were removed from your series.")
                    } icon: {
                        Image(systemName: "photo.badge.minus")
                    }
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .padding()
                    .padding(.bottom, 80)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onTapGesture { library.acknowledgeRemovedPhotos() }
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier("removedPhotosNotice")
                }
            }
            .animation(.snappy, value: count > 0)
            .task(id: count) {
                guard count > 0 else { return }
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                library.acknowledgeRemovedPhotos()
            }
    }
}

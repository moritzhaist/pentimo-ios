import SwiftUI

/// Picks a series to continue: its latest photo becomes the reference and its zoom is restored.
struct SeriesReferencePicker: View {
    let library: SeriesLibrary
    let choose: (Series) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(library.series) { series in
                        Button {
                            choose(series)
                        } label: {
                            SeriesRow(series: series, library: library)
                        }
                        .tint(.primary)
                    }
                } footer: {
                    Text("The latest photo of the series lies over the camera image, and new photos are suggested for the series.")
                }
            }
            .navigationTitle("Reference from Series")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}

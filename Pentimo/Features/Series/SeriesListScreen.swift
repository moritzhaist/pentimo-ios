import SwiftUI

/// Overview of all series. Opened with the Series button at the top of the camera.
struct SeriesListScreen: View {
    @State private var viewModel: SeriesListViewModel
    /// Called when the user wants to take the next photo of a series.
    let startNewPhoto: (Series) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var seriesToDelete: Series?
    @State private var seriesToRename: Series?

    init(viewModel: SeriesListViewModel, startNewPhoto: @escaping (Series) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.startNewPhoto = startNewPhoto
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.series.isEmpty {
                    ContentUnavailableView {
                        Label("No Series Yet", systemImage: "square.stack.3d.up")
                    } description: {
                        Text("Take a photo and choose “Add to Series”. Next time, start from the series to line up the same shot.")
                    }
                } else {
                    list
                }
            }
            .navigationTitle("Series")
            .navigationDestination(for: Series.self) { series in
                SeriesDetailScreen(
                    viewModel: SeriesDetailViewModel(series: series, library: viewModel.library),
                    startNewPhoto: startNewPhoto
                )
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                        .accessibilityIdentifier("closeSeries")
                }
            }
            .seriesDeletionDialog(series: $seriesToDelete) { series, deletingPhotos in
                Task { await viewModel.delete(series, deletingPhotos: deletingPhotos) }
            }
            .renameSeriesAlert(series: $seriesToRename) { series, name in
                Task { await viewModel.rename(series, to: name) }
            }
            .errorAlert(message: $viewModel.errorMessage)
        }
        .removedPhotosNotice(library: viewModel.library)
    }

    private var list: some View {
        List {
            ForEach(viewModel.series) { series in
                NavigationLink(value: series) {
                    SeriesRow(series: series, library: viewModel.library)
                }
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { seriesToDelete = series }
                    Button("Rename", systemImage: "pencil") { seriesToRename = series }
                }
                .contextMenu {
                    Button("New Photo", systemImage: "camera") { startNewPhoto(series) }
                    Button("Rename", systemImage: "pencil") { seriesToRename = series }
                    Button("Delete", systemImage: "trash", role: .destructive) { seriesToDelete = series }
                }
            }
        }
    }
}

extension View {
    /// Asks how to delete a series: keep the photos in the library, or delete them too.
    func seriesDeletionDialog(series: Binding<Series?>, delete: @escaping (Series, Bool) -> Void) -> some View {
        confirmationDialog(
            Text("Delete “\(series.wrappedValue?.name ?? "")”?"),
            isPresented: Binding(get: { series.wrappedValue != nil }, set: { if !$0 { series.wrappedValue = nil } }),
            titleVisibility: .visible,
            presenting: series.wrappedValue
        ) { item in
            Button("Delete Series, Keep Photos", role: .destructive) { delete(item, false) }
            Button("Delete Series and Photos", role: .destructive) { delete(item, true) }
        } message: { _ in
            // swiftlint:disable:next line_length
            Text("The album is removed. Photos stay in your photo library unless you delete them too. Photos that are also in another series are always kept.")
        }
    }

    /// Asks for a new series name.
    func renameSeriesAlert(series: Binding<Series?>, rename: @escaping (Series, String) -> Void) -> some View {
        modifier(RenameSeriesAlert(series: series, rename: rename))
    }

    /// Shows an error message as an alert.
    func errorAlert(message: Binding<String?>) -> some View {
        alert(
            "Something went wrong",
            isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}

private struct RenameSeriesAlert: ViewModifier {
    @Binding var series: Series?
    let rename: (Series, String) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .alert(
                "Rename Series",
                isPresented: Binding(get: { series != nil }, set: { if !$0 { series = nil } }),
                presenting: series
            ) { item in
                TextField("Name", text: $name)
                Button("Cancel", role: .cancel) {}
                Button("Rename") { rename(item, name) }
            }
            .onChange(of: series) { _, newValue in
                name = newValue?.name ?? ""
            }
    }
}

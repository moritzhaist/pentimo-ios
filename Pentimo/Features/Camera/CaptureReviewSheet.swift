import SwiftUI

/// Shown after taking a photo: save it only, or add it to a series.
struct CaptureReviewSheet: View {
    let pending: PendingPhoto
    let viewModel: CameraViewModel
    @State private var isChoosingSeries = false
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.spacing * 1.5) {
                preview
                VStack(spacing: Theme.spacing) {
                    if let series = viewModel.activeSeries {
                        Button {
                            save(to: .series(series))
                        } label: {
                            Label {
                                Text("Add to “\(series.name)”")
                            } icon: {
                                Image(systemName: "square.stack.3d.up.fill")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent)
                        .accessibilityIdentifier("addToActiveSeries")
                    }
                    Button {
                        isChoosingSeries = true
                    } label: {
                        Label(viewModel.activeSeries == nil ? "Add to Series" : "Other Series", systemImage: "square.stack.3d.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(viewModel.activeSeries == nil ? AnyPrimitiveButtonStyle(.glassProminent) : AnyPrimitiveButtonStyle(.glass))
                    .accessibilityIdentifier("addToSeries")
                    Button {
                        save(to: .libraryOnly)
                    } label: {
                        Label("Save Only", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .accessibilityIdentifier("saveOnly")
                }
                .controlSize(.large)
                .disabled(isSaving)
            }
            .padding()
            .navigationTitle("New Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard", systemImage: "trash", role: .destructive) {
                        viewModel.discardPendingPhoto()
                    }
                    .accessibilityIdentifier("discard")
                }
            }
            .navigationDestination(isPresented: $isChoosingSeries) {
                SeriesPicker(library: viewModel.seriesLibrary) { destination in
                    save(to: destination)
                }
            }
        }
        .interactiveDismissDisabled()
    }

    private var preview: some View {
        Group {
            if let image = pending.preview {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 16))
                    .accessibilityLabel("The photo you just took")
            } else {
                RoundedRectangle(cornerRadius: 16).fill(.quaternary)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func save(to destination: PhotoDestination) {
        isSaving = true
        Task {
            await viewModel.savePendingPhoto(to: destination)
            isSaving = false
        }
    }
}

/// Lists the series to add a photo to, plus a field to start a new one.
///
/// A photo can belong to several series; those it is already in are marked and cannot be chosen again.
struct SeriesPicker: View {
    let library: SeriesLibrary
    /// The photo to add, if it exists already, to mark the series it is in.
    var assetIdentifier: String?
    let choose: (PhotoDestination) -> Void
    @State private var newName = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        List {
            Section("New Series") {
                HStack {
                    TextField(library.suggestedName(), text: $newName)
                        .focused($isNameFocused)
                        .submitLabel(.done)
                        .onSubmit(createSeries)
                        .accessibilityIdentifier("newSeriesName")
                    Button("Create", action: createSeries)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("createSeries")
                }
            }
            if !library.series.isEmpty {
                Section("Series") {
                    ForEach(library.series) { series in
                        let isMember = containingSeries.contains { $0 === series }
                        Button {
                            choose(.series(series))
                        } label: {
                            HStack {
                                SeriesRow(series: series, library: library)
                                if isMember {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.tint)
                                        .accessibilityLabel("Already in this series")
                                }
                            }
                        }
                        .tint(.primary)
                        .disabled(isMember)
                    }
                }
            }
        }
        .navigationTitle("Add to Series")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isNameFocused = library.series.isEmpty }
    }

    private var containingSeries: [Series] {
        assetIdentifier.map { library.series(containing: $0) } ?? []
    }

    private func createSeries() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        choose(.newSeries(name: name.isEmpty ? library.suggestedName() : name))
    }
}

/// Type-erases a primitive button style, so the style can depend on state.
struct AnyPrimitiveButtonStyle: PrimitiveButtonStyle {
    private let makeBodyClosure: (Configuration) -> AnyView

    init(_ style: some PrimitiveButtonStyle) {
        makeBodyClosure = { AnyView(style.makeBody(configuration: $0)) }
    }

    func makeBody(configuration: Configuration) -> some View {
        makeBodyClosure(configuration)
    }
}

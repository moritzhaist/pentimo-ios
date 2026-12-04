import SwiftData

/// Creates the SwiftData container for series and photo metadata.
///
/// The models are written to be CloudKit-compatible (optional or defaulted properties,
/// optional relationships), so iCloud sync can be switched on later without a migration.
/// Sync stays off until the app has a paid developer team with the iCloud capability.
enum PersistenceController {
    /// All persistent model types of the app.
    static let schema = Schema([Series.self, SeriesPhoto.self])

    /// Builds the container.
    /// - Parameter inMemory: Keeps data in memory only; used by tests and previews.
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            // Without a store the app cannot work at all; failing loudly here is intended.
            fatalError("Could not create the SwiftData container: \(error)")
        }
    }
}

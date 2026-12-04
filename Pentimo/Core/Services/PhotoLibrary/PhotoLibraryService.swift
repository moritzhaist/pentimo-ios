/// How much of the photo library the app may use.
enum PhotoLibraryAuthorization: Equatable, Sendable {
    /// The user has not been asked yet.
    case notDetermined
    /// Full read and write access.
    case authorized
    /// Access to a user-selected subset of photos only.
    case limited
    /// The user denied access, or it is restricted.
    case denied
}

/// Access to the system photo library.
///
/// Photos themselves always live in the photo library; Pentimo only stores their
/// asset identifiers. Saving and album handling will be added with the camera feature.
protocol PhotoLibraryService: AnyObject {
    /// The current photo library permission for reading and writing.
    var authorization: PhotoLibraryAuthorization { get }

    /// Asks the user for read and write access if not decided yet.
    /// - Returns: The permission after the request.
    func requestAuthorization() async -> PhotoLibraryAuthorization
}

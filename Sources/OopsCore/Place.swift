import Foundation

/// Where the app lies. Opened straight from its disk image, it works, but cannot update and would be gone after a restart.
public enum Place {
    /// Also true for the temporary place from which macOS runs a fresh download. Being allowed to write says nothing:
    /// without administrator rights that is forbidden in Applications too.
    public static func isReadOnly(_ app: URL) -> Bool {
        // If macOS does not say, the app counts as installed.
        (try? app.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? false
    }

    /// What the window says when it opens. Anything else there is to say comes first.
    public static func message(_ other: String?, app: String, isReadOnly: Bool) -> String? {
        other ?? (isReadOnly ? "Move \(app) to Applications." : nil)
    }
}

import Foundation

/// What macOS must confirm about a downloaded app before it may replace this one.
public enum Signature {
    /// Signed with the team's Developer ID, notarized by Apple, and with one of these bundle identifiers.
    public static func requirement(identifiers: [String], team: String) -> String {
        let names = identifiers.map { "identifier \"\($0)\"" }.joined(separator: " or ")
        return "anchor apple generic and (\(names)) and certificate leaf[subject.OU] = \"\(team)\""
            + " and certificate 1[field.1.2.840.113635.100.6.2.6] exists and notarized"
    }
}

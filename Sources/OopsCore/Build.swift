import Foundation

/// A version with its build number, written as Apple does: "1.0.2 (10)".
/// The build number counts every release of Oops, so each release has a larger one than the last.
public struct Build: Equatable, CustomStringConvertible, Sendable {
    public let version: Version
    public let number: Int

    public init(version: Version, number: Int) {
        self.version = version
        self.number = number
    }

    /// From an Info.plist: `CFBundleShortVersionString` and `CFBundleVersion`.
    public init?(info: [String: Any]) {
        guard let version = (info["CFBundleShortVersionString"] as? String).flatMap(Version.init),
              let text = info["CFBundleVersion"] as? String, let number = Int(text), number > 0, String(number) == text else { return nil }
        self.init(version: version, number: number)
    }

    /// This copy of Oops.
    public static var current: Build? { Bundle.main.infoDictionary.flatMap(Build.init(info:)) }

    public var description: String { "\(version) (\(number))" }

    /// An update must be newer in both, so an old build cannot pass for a new one.
    public func isNewer(than other: Build) -> Bool { other.version < version && other.number < number }

    /// The larger version and the larger number of the two: what an update has to beat.
    public static func newest(_ a: Build, _ b: Build) -> Build {
        Build(version: max(a.version, b.version), number: max(a.number, b.number))
    }
}

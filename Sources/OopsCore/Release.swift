import Foundation

extension Data {
    /// Collects an answer from the network and stops as soon as it is longer than it may be.
    public init<Bytes: AsyncSequence>(_ bytes: Bytes, limit: Int) async throws where Bytes.Element == UInt8 {
        self.init()
        for try await byte in bytes {
            guard count < limit else { throw OopsError("The answer is too long.") }
            append(byte)
        }
    }
}

/// The newest release on GitHub. Its API is not used: it answers only 60 times an hour for everyone behind one address.
public struct Release: Equatable, Sendable {
    public let version: Version
    public let zip: URL
    /// Oops is under 1 MB, packed or not. Anything far larger is not Oops.
    public static let maxSize = 50_000_000

    /// This page leads to the page of the newest release.
    public static func latest(of repository: String) throws -> URL {
        guard let page = URL(string: "https://github.com/\(repository)/releases/latest") else { throw OopsError("There is nowhere to ask for updates.") }
        return page
    }

    /// Reads where `latest` leads. Only the version is taken from the answer, and only if everything else is as expected.
    public init(status: Int, location: String?, repository: String) throws {
        let start = "https://github.com/\(repository)/releases/tag/v"
        guard status == 302, let location, location.hasPrefix(start) else { throw OopsError("GitHub named no release.") }
        let name = String(location.dropFirst(start.count))
        guard let version = Version(name), version.parts.count == 3, version.description == name,
              let zip = URL(string: "https://github.com/\(repository)/releases/download/v\(version)/Oops.zip") else {
            throw OopsError("GitHub named no release.")
        }
        self.version = version
        self.zip = zip
    }

    /// The exact size of the download, from its Content-Length.
    public static func size(_ length: String?) throws -> Int {
        guard let length, let size = Int(length), (1...maxSize).contains(size) else { throw OopsError("The download has a wrong size.") }
        return size
    }

    /// The app itself and nothing next to it.
    public static func onlyApp(in folder: URL) throws -> URL {
        guard try names(in: folder) == ["Oops.app"], let app = Unpack.app(named: "Oops.app", in: folder) else {
            throw OopsError("The download is not an Oops app.")
        }
        return app
    }

    /// Every name in a folder. Not `FileManager`: it does not tell about names that begin with "._".
    private static func names(in folder: URL) throws -> [String] {
        guard let stream = opendir(folder.path) else { throw OopsError("Could not read the download.") }
        defer { closedir(stream) }
        var names: [String] = []
        while let entry = readdir(stream) {
            names.append(withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) { String(cString: $0) }
            })
        }
        return names.filter { $0 != "." && $0 != ".." }
    }

    /// Read from the disk every time. `Bundle` remembers its first answer for a path.
    public static func version(of app: URL) -> Version? {
        (info(of: app)?["CFBundleShortVersionString"] as? String).flatMap(Version.init)
    }

    /// The version and the build number, read from the disk every time.
    public static func build(of app: URL) -> Build? { info(of: app).flatMap(Build.init(info:)) }

    private static func info(of app: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: app.appending(path: "Contents/Info.plist")) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }
}

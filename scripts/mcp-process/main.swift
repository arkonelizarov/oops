// A stand-in for Oops, built from the shared MCP file and OopsCore, to test the processes: what stays after SIGKILL,
// a closed input, signals, and several writers of the rules at once. It never touches Oops's own settings or folders:
// the rules are kept in a file whose folder comes in the request. Built and run by scripts/test-mcp-process.sh.
import Foundation

/// Settings in one property list, read from the disk every time and written in one step, as macOS does for the app.
final class FileStore: SettingsStore {
    let file: URL
    init(_ folder: URL) { file = folder.appending(path: "settings.plist") }
    private func all() -> [String: Any] {
        (try? Data(contentsOf: file)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] } ?? [:]
    }
    private func save(_ values: [String: Any]) {
        try? PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0).write(to: file, options: .atomic)
    }
    func object(forKey key: String) -> Any? { all()[key] }
    func set(_ value: Any?, forKey key: String) { var values = all(); values[key] = value; save(values) }
    func removeObject(forKey key: String) { set(nil, forKey: key) }
}

@MainActor
func app() -> MCPApp {
    let add = MCPTool(name: "add_rules", title: "Add rules", description: "Waits, then adds rules, one change after another.",
                      hints: .init(readOnly: false, destructive: false, idempotent: false, openWorld: false),
                      arguments: [MCPArgument("folder", "Where the rules are kept.", .string(minLength: 2, maxLength: 1024, prefix: "/"), isRequired: true),
                                  MCPArgument("count", "How many.", .integer(minimum: 1, maximum: 200), isRequired: true),
                                  MCPArgument("name", "Their name.", .string(minLength: 1, maxLength: 20), isRequired: true),
                                  MCPArgument("wait", "Milliseconds before it begins.", .integer(minimum: 0, maximum: 10_000))]) { arguments, call in
        try? await Task.sleep(for: .milliseconds(arguments["wait"]?.int ?? 0))
        // As a slow tool would: after waiting, nothing begins once Claude has gone. The writers, without waiting, begin at once.
        if arguments["wait"] != nil, call.isStopped { return .message("Stopped before it began.", isError: true) }
        let folder = URL(filePath: arguments["folder"]?.string ?? "/nonexistent")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = FileStore(folder), count = arguments["count"]?.int ?? 0, name = arguments["name"]?.string ?? ""
        var added = 0
        for number in 0..<count {
            let rule = Rule(app: "\(name)-\(number)", name: "\(name) \(number)", layout: "en")
            if (try? RuleStore.change(store, lock: folder.appending(path: "rules.lock"), synchronize: {}) { $0 + [rule] }) != nil { added += 1 }
        }
        return MCPResult(["added": .int(added)])
    }
    return MCPApp(name: "test", title: "Test", version: "1", instructions: "", tools: [add], isAllowed: { true },
                  whereToAllow: "", replacedBy: { nil })
}

switch MCPMode.asked(CommandLine.arguments) {
case .yes: MCPMode.run { app() }
case .wrongly, .no:
    FileHandle.standardError.write(Data("Usage: mcp-process --mcp\n".utf8))
    exit(64)
}

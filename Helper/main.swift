import Foundation

// Tiny helper called by Claude Code hooks and the status line.
// It keeps only what ClaudeCore allows, writes one small file, and always exits 0.
// It works when the app is closed: the app reads the files later.

setvbuf(stdout, nil, _IOFBF, 0)

let mode = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""
let input = FileHandle.standardInput.readDataToEndOfFile()

// <support>/bin/<this tool>: the support folder is two levels up.
let support = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let events = support.appendingPathComponent("events", isDirectory: true)

func store(_ event: ClaudeEvent) {
    guard let data = try? JSONEncoder().encode(event) else { return }
    let fm = FileManager.default
    try? fm.createDirectory(at: events, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let stamp = Int(event.time * 1000)
    let name = "\(stamp)-\(UUID().uuidString)"
    let temp = events.appendingPathComponent(".\(name).tmp")
    let final = events.appendingPathComponent("\(name).json")
    do {
        try data.write(to: temp)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temp.path)
        try fm.moveItem(at: temp, to: final)
    } catch { try? fm.removeItem(at: temp) }
}

switch mode {
case "hook":
    if let event = ClaudeHookInput.hookEvent(from: input) { store(event) }
case "statusline":
    if let event = ClaudeHookInput.usageEvent(from: input) { store(event) }
    // An existing status line keeps working: same stdin, its output unchanged.
    let saved = support.appendingPathComponent("previous-statusline.json")
    if let data = try? Data(contentsOf: saved),
       let object = try? JSONSerialization.jsonObject(with: data) as? [String: String],
       let command = object["command"], !command.isEmpty {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", command]
        let stdin = Pipe(), stdout = Pipe()
        task.standardInput = stdin
        task.standardOutput = stdout
        task.standardError = FileHandle.nullDevice
        if (try? task.run()) != nil {
            stdin.fileHandleForWriting.write(input)
            try? stdin.fileHandleForWriting.close()
            let out = stdout.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            FileHandle.standardOutput.write(out)
        }
    }
default:
    break
}
exit(0)

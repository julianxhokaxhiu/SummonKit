import Foundation

private let depRegistryKey = "HKLM\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Image File Execution Options"
private let depRegistryKeyOutput = "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Image File Execution Options"
private let kernelRegistryKey = "HKLM\\System\\CurrentControlSet\\Control\\Session Manager"
private let kernelRegistryKeyOutput = "HKEY_LOCAL_MACHINE\\System\\CurrentControlSet\\Control\\Session Manager\\kernel"

enum WineDEPError: LocalizedError {
    case commandFailed(String)
    case invalidValue(String)
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .commandFailed(let output): return "Wine registry command failed: \(output)"
        case .invalidValue(let executable): return "Unsupported DEP mitigation value for \(executable)."
        case .invalidOutput: return "Could not decode Wine registry output."
        }
    }
}

func configureWineDEP(executables: [String], run: ([String]) throws -> (Int32, String)) throws {
    guard !executables.isEmpty else { return }
    let targetKeys = Set(executables.map { "\(depRegistryKeyOutput)\\\($0)".lowercased() })
    var existing: [String: (String, String)] = [:]
    for key in [depRegistryKey, kernelRegistryKey] {
        let (status, output) = try run(["reg", "query", key, "/s"])
        guard status == 0 else { throw WineDEPError.commandFailed(output) }
        var currentKey = ""
        for line in output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.uppercased().hasPrefix("HKEY_") {
                currentKey = trimmed.lowercased()
                continue
            }
            guard targetKeys.contains(currentKey) || currentKey == kernelRegistryKeyOutput.lowercased() else {
                continue
            }
            let fields = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
            if fields.count >= 2 && fields[0].caseInsensitiveCompare("MitigationOptions") == .orderedSame {
                guard fields.count == 3 else { throw WineDEPError.invalidValue(currentKey) }
                existing[currentKey] = (fields[1].uppercased(), fields[2])
            }
        }
    }

    func firstByte(type: String, value: String, name: String) throws -> UInt8 {
        if type == "REG_BINARY" {
            guard value.count >= 2, value.count.isMultiple(of: 2),
                  value.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }),
                  let byte = UInt8(value.prefix(2), radix: 16) else {
                throw WineDEPError.invalidValue(name)
            }
            return byte
        } else if type == "REG_DWORD" || type == "REG_QWORD" {
            let digits = value.lowercased().hasPrefix("0x") ? String(value.dropFirst(2)) : value
            guard let flags = UInt64(digits, radix: 16),
                  type != "REG_DWORD" || flags <= UInt32.max else {
                throw WineDEPError.invalidValue(name)
            }
            return UInt8(truncatingIfNeeded: flags)
        }
        throw WineDEPError.invalidValue(name)
    }

    let global = existing[kernelRegistryKeyOutput.lowercased()]
    let globalFirstByte = try global.map { try firstByte(type: $0.0, value: $0.1, name: kernelRegistryKey) } ?? 0
    var updates: [[String]] = []
    for executable in executables {
        let key = "\(depRegistryKey)\\\(executable)"
        let outputKey = "\(depRegistryKeyOutput)\\\(executable)".lowercased()
        let (type, value) = existing[outputKey] ?? ("REG_BINARY", "0000000000000000")
        let oldFirstByte = try firstByte(type: type, value: value, name: executable)
        let sehop = oldFirstByte & 7 == 0 ? globalFirstByte & 4 : oldFirstByte & 4
        let newFirstByte = oldFirstByte | sehop | 3
        let updated: String
        if type == "REG_BINARY" {
            updated = String(format: "%02x", newFirstByte) + value.dropFirst(2)
        } else {
            let digits = value.lowercased().hasPrefix("0x") ? String(value.dropFirst(2)) : value
            guard let flags = UInt64(digits, radix: 16) else { throw WineDEPError.invalidValue(executable) }
            updated = "0x" + String(flags | UInt64(newFirstByte), radix: 16)
        }
        if existing[outputKey] != nil && oldFirstByte == newFirstByte { continue }
        updates.append([
            "reg", "add", key, "/v", "MitigationOptions", "/t", type, "/d", updated, "/f"
        ])
    }
    for update in updates {
        let (writeStatus, writeOutput) = try run(update)
        guard writeStatus == 0 else { throw WineDEPError.commandFailed(writeOutput) }
    }
}

func configureWineDEP(executables: [String], wine: URL) throws {
    try configureWineDEP(executables: executables) { arguments in
        let process = Process()
        let pipe = Pipe()
        process.executableURL = wine
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let output = String(data: data, encoding: .utf8) else { throw WineDEPError.invalidOutput }
        return (process.terminationStatus, output)
    }
}

import Foundation

@main
struct TestWineDEP {
    static func main() throws {
        if CommandLine.arguments.count == 2 {
            try configureWineDEP(executables: ["ff7_en.exe", "ff8.exe"], wine: URL(fileURLWithPath: CommandLine.arguments[1]))
            return
        }

        let imageKey = "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Image File Execution Options"
        let kernelKey = "HKEY_LOCAL_MACHINE\\System\\CurrentControlSet\\Control\\Session Manager\\kernel"
        let output = """
        \(imageKey)\\FF7_EN.EXE
            MitigationOptions    REG_BINARY    0001000000000000
        \(imageKey)\\ff8.exe
            MitigationOptions    REG_DWORD    0x104
        \(imageKey)\\other.exe
            MitigationOptions    REG_SZ    unrelated value
        """
        let global = """
        \(kernelKey)
            MitigationOptions    REG_BINARY    0400000000000000
        """
        var commands: [[String]] = []
        try configureWineDEP(executables: ["ff7_en.exe", "ff8.exe", "ff7.exe"]) { arguments in
            commands.append(arguments)
            if arguments[1] == "query" {
                return (0, arguments[2].contains("Image File Execution Options") ? output : global)
            }
            return (0, "")
        }
        precondition(commands.count == 5)
        precondition(commands[2].suffix(5).elementsEqual(["/t", "REG_BINARY", "/d", "0701000000000000", "/f"]))
        precondition(commands[3].suffix(5).elementsEqual(["/t", "REG_DWORD", "/d", "0x107", "/f"]))
        precondition(commands[4].suffix(5).elementsEqual(["/t", "REG_BINARY", "/d", "0700000000000000", "/f"]))

        try configureWineDEP(executables: []) { _ in
            fatalError("Unrelated products must not modify the registry")
        }
        try configureWineDEP(executables: ["ff8.exe"]) { arguments in
            precondition(arguments[1] == "query", "Already configured DEP must not be rewritten")
            return (0, arguments[2].contains("Image File Execution Options")
                ? "\(imageKey)\\ff8.exe\n    MitigationOptions    REG_DWORD    0x107"
                : global)
        }

        var writes = 0
        do {
            try configureWineDEP(executables: ["ff7_en.exe"]) { arguments in
                if arguments[1] == "add" { writes += 1 }
                return (0, arguments[2].contains("Image File Execution Options")
                    ? "\(imageKey)\\ff7_en.exe\n    MitigationOptions    REG_SZ    invalid"
                    : "")
            }
            fatalError("Expected unsupported registry value to fail")
        } catch WineDEPError.invalidValue {
            precondition(writes == 0)
        }
        do {
            try configureWineDEP(executables: ["ff8.exe"]) { _ in (1, "registry unavailable") }
            fatalError("Expected registry failure")
        } catch WineDEPError.commandFailed(let message) {
            precondition(message == "registry unavailable")
        }
        do {
            try configureWineDEP(executables: ["ff8.exe"]) { arguments in
                arguments[1] == "query" ? (0, "") : (1, "write failed")
            }
            fatalError("Expected registry write failure")
        } catch WineDEPError.commandFailed(let message) {
            precondition(message == "write failed")
        }
        print("Wine DEP configuration tests passed")
    }
}

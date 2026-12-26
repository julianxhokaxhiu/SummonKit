import Foundation

@main
struct TestDXMT {
    static func main() throws {
        if CommandLine.arguments.count == 3 {
            try installDXMT(payload: URL(fileURLWithPath: CommandLine.arguments[1]),
                            prefix: URL(fileURLWithPath: CommandLine.arguments[2]))
            return
        }
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? manager.removeItem(at: root) }
        let payload = root.appendingPathComponent("DXMT")
        let prefix = root.appendingPathComponent("prefix")
        let names = ["d3d11.dll", "dxgi.dll", "d3d10core.dll", "winemetal.dll"]
        let pairs = [("x64", "system32"), ("x32", "syswow64")]
        let builtin = Data(repeating: 0, count: 0x40) + Data("Wine builtin DLL\0".utf8)

        for (architecture, directory) in pairs {
            let source = payload.appendingPathComponent(architecture)
            let destination = prefix.appendingPathComponent("drive_c/windows/\(directory)")
            try manager.createDirectory(at: source, withIntermediateDirectories: true)
            try manager.createDirectory(at: destination, withIntermediateDirectories: true)
            for name in names {
                try Data("\(architecture)-\(name)".utf8).write(to: source.appendingPathComponent(name))
                try builtin.write(to: destination.appendingPathComponent(name))
            }
        }

        let conflict = prefix.appendingPathComponent("drive_c/windows/syswow64/dxgi.dll")
        let original = Data("custom DLL".utf8)
        try original.write(to: conflict)
        do {
            try installDXMT(payload: payload, prefix: prefix)
            fatalError("Expected conflicting DLL to be rejected")
        } catch DXMTInstallationError.conflictingDLL(let file) {
            precondition(file == conflict)
        }
        let conflictContents = try Data(contentsOf: conflict)
        precondition(conflictContents == original)
        let first = prefix.appendingPathComponent("drive_c/windows/system32/d3d11.dll")
        let firstContents = try Data(contentsOf: first)
        precondition(firstContents == builtin)

        try builtin.write(to: conflict)
        let missing = payload.appendingPathComponent("x32/d3d11.dll")
        try manager.removeItem(at: missing)
        do {
            try installDXMT(payload: payload, prefix: prefix)
            fatalError("Expected missing DLL to be rejected")
        } catch DXMTInstallationError.missing(let file) {
            precondition(file == missing)
        }
        let unchangedContents = try Data(contentsOf: first)
        precondition(unchangedContents == builtin)

        try Data("x32-d3d11.dll".utf8).write(to: missing)
        try installDXMT(payload: payload, prefix: prefix)
        try installDXMT(payload: payload, prefix: prefix)
        for (architecture, directory) in pairs {
            for name in names {
                let source = payload.appendingPathComponent("\(architecture)/\(name)")
                let destination = prefix.appendingPathComponent("drive_c/windows/\(directory)/\(name)")
                precondition(manager.contentsEqual(atPath: source.path, andPath: destination.path))
            }
        }
        print("DXMT installation tests passed")
    }
}

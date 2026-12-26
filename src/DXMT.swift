import Foundation

enum DXMTInstallationError: LocalizedError {
    case missing(URL)
    case conflictingDLL(URL)

    var errorDescription: String? {
        switch self {
        case .missing(let file):
            return "DXMT runtime file or prefix directory is missing: \(file.path)"
        case .conflictingDLL(let file):
            return "An existing non-Wine DLL would be overwritten: \(file.path). Back it up and remove it before launching."
        }
    }
}

func installDXMT(payload: URL, prefix: URL) throws {
    let manager = FileManager.default
    let windows = prefix.appendingPathComponent("drive_c/windows")
    let files = ["d3d11.dll", "dxgi.dll", "d3d10core.dll", "winemetal.dll"]
    let directories = [("x64", "system32"), ("x32", "syswow64")]
    var copies: [(URL, URL)] = []
    let builtinMarker = Data("Wine builtin DLL\0".utf8)

    for (architecture, directory) in directories {
        let destinationDirectory = windows.appendingPathComponent(directory)
        guard manager.fileExists(atPath: destinationDirectory.path) else {
            throw DXMTInstallationError.missing(destinationDirectory)
        }
        for name in files {
            let source = payload.appendingPathComponent(architecture).appendingPathComponent(name)
            let destination = destinationDirectory.appendingPathComponent(name)
            guard manager.fileExists(atPath: source.path) else {
                throw DXMTInstallationError.missing(source)
            }
            if manager.fileExists(atPath: destination.path) {
                if manager.contentsEqual(atPath: source.path, andPath: destination.path) {
                    continue
                }
                let existing = try Data(contentsOf: destination)
                guard existing.count >= 0x40 + builtinMarker.count,
                      existing.subdata(in: 0x40..<(0x40 + builtinMarker.count)) == builtinMarker else {
                    throw DXMTInstallationError.conflictingDLL(destination)
                }
            }
            copies.append((source, destination))
        }
    }

    for (source, destination) in copies {
        try Data(contentsOf: source).write(to: destination, options: .atomic)
    }
}

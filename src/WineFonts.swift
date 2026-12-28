import CoreText
import Foundation

private let fontLinkKey = "HKLM\\Software\\Microsoft\\Windows NT\\CurrentVersion\\FontLink\\SystemLink"
private let installedFontsKey = "HKLM\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts"
private let emojiFontRegistryName = "SummonKit Noto Emoji de6c1883 (TrueType)"
private let primaryFonts = ["Microsoft Sans Serif", "Tahoma"]
private let wineFontsKey = "HKCU\\Software\\Wine\\Fonts"
private let replacementSection = "HKEY_CURRENT_USER\\Software\\Wine\\Fonts\\Replacements"

enum WineFontsError: LocalizedError {
    case noFallbackFonts
    case commandFailed(String)
    case invalidOutput
    case invalidValue(String)
    case fontConflict(URL)

    var errorDescription: String? {
        switch self {
        case .noFallbackFonts: return "No suitable macOS fallback fonts were found."
        case .commandFailed(let output): return "Wine font registry command failed: \(output)"
        case .invalidOutput: return "Could not decode Wine font registry output."
        case .invalidValue(let font): return "Unsupported Wine font link value for \(font)."
        case .fontConflict(let path): return "An existing font would be overwritten: \(path.path)"
        }
    }
}

func macOSWineFallbackFonts() -> [String] {
    let base = CTFontCreateWithName("Arial Unicode MS" as CFString, 12, nil)
    let families = ["Arial Unicode MS", "Hiragino Sans GB", "Heiti SC", "Heiti TC",
                    "Apple SD Gothic Neo", "Apple Symbols"]
    let samples = ["日", "中", "한", "ع", "א", "अ", "ক", "ગ", "ਗ", "த", "త", "ಕ",
                   "മ", "සි", "ก", "ກ", "က", "ខ", "ཀ", "ა", "Ա", "ሀ", "Ꭰ", "ᐊ", "ᠠ", "𝄞"]
    var links: [String] = []
    let fonts = families.compactMap { family -> CTFont? in
        let font = CTFontCreateWithName(family as CFString, 12, nil)
        return (CTFontCopyFamilyName(font) as String).caseInsensitiveCompare(family) == .orderedSame ? font : nil
    } + samples.map { sample in
        let text = sample as NSString
        return CTFontCreateForString(base, text, CFRange(location: 0, length: text.length))
    }
    for font in fonts {
        let family = CTFontCopyFamilyName(font) as String
        guard family != "LastResort",
              let url = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL,
              url.lastPathComponent.unicodeScalars.allSatisfy(\.isASCII),
              FileManager.default.fileExists(atPath: url.path) else { continue }
        let link = "\(url.lastPathComponent),\(family)"
        if !links.contains(link) { links.append(link) }
    }
    return links
}

func macOSWineFontReplacements() throws -> [String: String] {
    func fontName(_ candidates: [String], covering text: String) -> String? {
        let characters = Array(text.utf16)
        for candidate in candidates {
            let font = CTFontCreateWithName(candidate as CFString, 12, nil)
            guard (CTFontCopyFamilyName(font) as String).caseInsensitiveCompare(candidate) == .orderedSame else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: characters.count)
            guard CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count),
                  glyphs.allSatisfy({ $0 != 0 }) else { continue }
            return CTFontCopyFullName(font) as String
        }
        return nil
    }

    guard let cjk = fontName(["Arial Unicode MS", "Hiragino Sans GB", "Heiti SC"], covering: "中文简体日本語") else {
        throw WineFontsError.noFallbackFonts
    }
    guard let korean = fontName(["Arial Unicode MS", "Apple SD Gothic Neo"], covering: "한글") else {
        throw WineFontsError.noFallbackFonts
    }
    let cjkNames = ["Yu Gothic UI", "Yu Gothic", "Meiryo UI", "Meiryo", "MS Gothic", "MS UI Gothic",
                    "Microsoft YaHei UI", "Microsoft YaHei", "SimSun",
                    "Microsoft JhengHei UI", "Microsoft JhengHei", "MingLiU"]
    var replacements = Dictionary(uniqueKeysWithValues: cjkNames.map { ($0, cjk) })
    replacements["Malgun Gothic"] = korean
    replacements["Gulim"] = korean
    replacements["Segoe UI Emoji"] = "Noto Emoji"
    return replacements
}

func wineFontReplacementImport(registry: String, replacements: [String: String]) throws -> String? {
    guard registry.contains("[HKEY_CURRENT_USER\\Software\\Wine\\Fonts]") else {
        throw WineFontsError.invalidOutput
    }
    var inReplacements = false
    var existing: Set<String> = []
    for line in registry.components(separatedBy: .newlines) {
        if line.hasPrefix("[") && line.hasSuffix("]") {
            inReplacements = line.dropFirst().dropLast().caseInsensitiveCompare(replacementSection) == .orderedSame
        } else if inReplacements, line.hasPrefix("\""), let end = line.range(of: "\"=") {
            existing.insert(String(line[line.index(after: line.startIndex)..<end.lowerBound]).lowercased())
        }
    }

    func escaped(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
    let entries = replacements.sorted { $0.key < $1.key }.filter { !existing.contains($0.key.lowercased()) }.map {
        "\"\(escaped($0.key))\"=\"\(escaped($0.value))\""
    }
    guard !entries.isEmpty else { return nil }
    return "Windows Registry Editor Version 5.00\r\n\r\n[\(replacementSection)]\r\n"
        + entries.joined(separator: "\r\n") + "\r\n"
}

func wineEmojiFontNeedsRegistration(registry: String, fileName: String) throws -> Bool {
    guard registry.contains("[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts]") else {
        throw WineFontsError.invalidOutput
    }
    let prefix = "\"\(emojiFontRegistryName)\"="
    for line in registry.components(separatedBy: .newlines) where line.lowercased().hasPrefix(prefix.lowercased()) {
        guard String(line.dropFirst(prefix.count)) == "\"\(fileName)\"" else {
            throw WineFontsError.invalidValue(emojiFontRegistryName)
        }
        return false
    }
    return true
}

func wineFontLinkUpdates(registry: String, fallbacks: [String]) throws -> [[String]] {
    guard !fallbacks.isEmpty else { throw WineFontsError.noFallbackFonts }
    guard registry.contains("[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\FontLink\\SystemLink]") else {
        throw WineFontsError.invalidOutput
    }
    let unfolded = registry.replacingOccurrences(of: "\\\r\n", with: "")
        .replacingOccurrences(of: "\\\n", with: "")
    var values: [String: [String]] = [:]
    for line in unfolded.components(separatedBy: .newlines) {
        for font in primaryFonts where line.hasPrefix("\"\(font)\"=") {
            let value = String(line.dropFirst(font.count + 3))
            if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 {
                var decoded = ""
                var escaped = false
                for character in value.dropFirst().dropLast() {
                    if escaped {
                        guard character == "\\" || character == "\"" else { throw WineFontsError.invalidValue(font) }
                        decoded.append(character)
                        escaped = false
                    } else if character == "\\" {
                        escaped = true
                    } else if character == "\"" {
                        throw WineFontsError.invalidValue(font)
                    } else {
                        decoded.append(character)
                    }
                }
                guard !escaped else { throw WineFontsError.invalidValue(font) }
                values[font] = decoded.isEmpty ? [] : [decoded]
                continue
            }
            guard value.hasPrefix("hex(7):") else { throw WineFontsError.invalidValue(font) }
            let parts = value.dropFirst(7).split(separator: ",", omittingEmptySubsequences: true)
            var bytes: [UInt8] = []
            for part in parts {
                let text = part.trimmingCharacters(in: .whitespaces)
                guard text.count == 2, let byte = UInt8(text, radix: 16) else {
                    throw WineFontsError.invalidValue(font)
                }
                bytes.append(byte)
            }
            guard bytes.count.isMultiple(of: 2), bytes.suffix(4).elementsEqual([0, 0, 0, 0]),
                  let decoded = String(data: Data(bytes), encoding: .utf16LittleEndian) else {
                throw WineFontsError.invalidValue(font)
            }
            let items = decoded.components(separatedBy: "\0")
            guard items.suffix(2).allSatisfy(\.isEmpty), !items.dropLast(2).contains("") else {
                throw WineFontsError.invalidValue(font)
            }
            values[font] = Array(items.dropLast(2))
        }
    }

    var updates: [[String]] = []
    for font in primaryFonts {
        let existing = values[font] ?? []
        var links = existing
        for fallback in fallbacks where !links.contains(where: { $0.caseInsensitiveCompare(fallback) == .orderedSame }) {
            links.append(fallback)
        }
        guard !links.contains(where: { $0.contains("|") }) else { throw WineFontsError.invalidValue(font) }
        if links == existing { continue }
        updates.append([
            "reg", "add", fontLinkKey, "/v", font, "/t", "REG_MULTI_SZ",
            "/s", "|", "/d", links.joined(separator: "|"), "/f"
        ])
    }
    return updates
}

func configureWineFonts(wine: URL, prefix: URL, emojiFont: URL) throws {
    let fonts = prefix.appendingPathComponent("drive_c/windows/Fonts")
    let destination = fonts.appendingPathComponent("SummonKit-NotoEmoji-de6c1883.ttf")
    let sourceData = try Data(contentsOf: emojiFont)
    if FileManager.default.fileExists(atPath: destination.path) {
        guard try Data(contentsOf: destination) == sourceData else { throw WineFontsError.fontConflict(destination) }
    } else {
        try sourceData.write(to: destination, options: .withoutOverwriting)
    }

    let fallbacks = macOSWineFallbackFonts()
    guard !fallbacks.isEmpty else { throw WineFontsError.noFallbackFonts }
    let tempName = "summonkit-fontlinks-\(UUID().uuidString).reg"
    let export = prefix.appendingPathComponent("drive_c/windows/temp").appendingPathComponent(tempName)
    defer { try? FileManager.default.removeItem(at: export) }

    func run(_ arguments: [String]) throws {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = wine
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw WineFontsError.commandFailed(String(decoding: data, as: UTF8.self))
        }
    }
    try run(["reg", "export", fontLinkKey, "C:\\windows\\temp\\\(tempName)", "/y"])
    let data = try Data(contentsOf: export)
    guard let registry = String(data: data, encoding: .utf16) else { throw WineFontsError.invalidOutput }
    for update in try wineFontLinkUpdates(registry: registry, fallbacks: fallbacks + ["\(destination.lastPathComponent),Noto Emoji"]) {
        try run(update)
    }

    try run(["reg", "export", installedFontsKey, "C:\\windows\\temp\\\(tempName)", "/y"])
    let installedData = try Data(contentsOf: export)
    guard let installedRegistry = String(data: installedData, encoding: .utf16) else {
        throw WineFontsError.invalidOutput
    }
    if try wineEmojiFontNeedsRegistration(registry: installedRegistry, fileName: destination.lastPathComponent) {
        try run(["reg", "add", installedFontsKey, "/v", emojiFontRegistryName, "/t", "REG_SZ",
                 "/d", destination.lastPathComponent, "/f"])
    }

    try run(["reg", "export", wineFontsKey, "C:\\windows\\temp\\\(tempName)", "/y"])
    let replacementData = try Data(contentsOf: export)
    guard let replacementRegistry = String(data: replacementData, encoding: .utf16) else {
        throw WineFontsError.invalidOutput
    }
    if let contents = try wineFontReplacementImport(registry: replacementRegistry, replacements: macOSWineFontReplacements()) {
        guard let data = ("\u{feff}" + contents).data(using: .utf16LittleEndian) else {
            throw WineFontsError.invalidOutput
        }
        try data.write(to: export)
        try run(["reg", "import", "C:\\windows\\temp\\\(tempName)"])
    }
}

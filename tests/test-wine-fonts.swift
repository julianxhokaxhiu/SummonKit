import Foundation

@main
struct TestWineFonts {
    static func registry(_ entries: [String: [String]]) -> String {
        let header = "Windows Registry Editor Version 5.00\r\n\r\n[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\FontLink\\SystemLink]\r\n"
        return header + entries.map { name, links in
            let data = (links.joined(separator: "\0") + "\0\0").data(using: .utf16LittleEndian)!
            let hex = data.map { String(format: "%02x", $0) }.joined(separator: ",\\\r\n  ")
            return "\"\(name)\"=hex(7):\(hex)"
        }.joined(separator: "\r\n")
    }

    static func main() throws {
        if CommandLine.arguments.count == 4 {
            try configureWineFonts(wine: URL(fileURLWithPath: CommandLine.arguments[1]),
                                   prefix: URL(fileURLWithPath: CommandLine.arguments[2]),
                                   emojiFont: URL(fileURLWithPath: CommandLine.arguments[3]))
            return
        }

        let fallback = "Arial Unicode.ttf,Arial Unicode MS"
        let existing = "日本語.ttf,Custom Font"
        let original = registry(["Tahoma": [existing], "Microsoft Sans Serif": [fallback]])
        let updates = try wineFontLinkUpdates(registry: original, fallbacks: [fallback, fallback])
        precondition(updates.count == 1)
        precondition(updates[0].suffix(5).elementsEqual(["/s", "|", "/d", "\(existing)|\(fallback)", "/f"]))
        let configured = registry(["Tahoma": [existing, fallback], "Microsoft Sans Serif": [fallback]])
        let unchanged = try wineFontLinkUpdates(registry: configured, fallbacks: [fallback])
        precondition(unchanged.isEmpty)
        let stringValue = registry([:]) + "\r\n\"Tahoma\"=\"日本語.ttf,Custom Font\""
        let stringUpdates = try wineFontLinkUpdates(registry: stringValue, fallbacks: [fallback])
        precondition(stringUpdates.first { $0.contains("Tahoma") }!.contains("\(existing)|\(fallback)"))

        let fontsHeader = "[HKEY_CURRENT_USER\\Software\\Wine\\Fonts]"
        let replacementHeader = "[HKEY_CURRENT_USER\\Software\\Wine\\Fonts\\Replacements]"
        let replacements = ["Meiryo UI": "Arial Unicode MS", "Segoe UI Emoji": "Noto Emoji"]
        let existingReplacement = """
        \(fontsHeader)
        "Meiryo UI"="Not a replacement"
        \(replacementHeader)
        "meiryo ui"="User font"
        """
        let imported = try wineFontReplacementImport(registry: existingReplacement, replacements: replacements)!
        precondition(!imported.contains("Meiryo UI"))
        precondition(imported.contains("\"Segoe UI Emoji\"=\"Noto Emoji\""))
        let alreadyConfigured = existingReplacement + "\n\"Segoe UI Emoji\"=\"Noto Emoji\""
        let noImport = try wineFontReplacementImport(registry: alreadyConfigured, replacements: replacements)
        precondition(noImport == nil)
        let emptyReplacements = try wineFontReplacementImport(registry: fontsHeader, replacements: replacements)!
        precondition(emptyReplacements.contains("\"Meiryo UI\"=\"Arial Unicode MS\""))
        let installedHeader = "[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts]"
        let emojiFile = "SummonKit-NotoEmoji-de6c1883.ttf"
        let needsRegistration = try wineEmojiFontNeedsRegistration(registry: installedHeader, fileName: emojiFile)
        precondition(needsRegistration)
        let registered = installedHeader + "\n\"SummonKit Noto Emoji de6c1883 (TrueType)\"=\"\(emojiFile)\""
        let alreadyRegistered = try wineEmojiFontNeedsRegistration(registry: registered, fileName: emojiFile)
        precondition(!alreadyRegistered)
        do {
            _ = try wineEmojiFontNeedsRegistration(registry: registered.replacingOccurrences(of: emojiFile, with: "custom.ttf"), fileName: emojiFile)
            fatalError("Expected conflicting emoji font registration to fail")
        } catch WineFontsError.invalidValue {}

        do {
            _ = try wineFontLinkUpdates(registry: original.replacingOccurrences(of: "hex(7):", with: "hex(4):"), fallbacks: [fallback])
            fatalError("Expected unsupported registry value to fail")
        } catch WineFontsError.invalidValue {}
        do {
            _ = try wineFontReplacementImport(registry: "bad export", replacements: replacements)
            fatalError("Expected invalid Wine font registry export to fail")
        } catch WineFontsError.invalidOutput {}
        do {
            _ = try wineFontLinkUpdates(registry: original, fallbacks: [])
            fatalError("Expected missing fallback fonts to fail")
        } catch WineFontsError.noFallbackFonts {}
        do {
            _ = try wineFontLinkUpdates(registry: "bad export", fallbacks: [fallback])
            fatalError("Expected invalid registry export to fail")
        } catch WineFontsError.invalidOutput {}
        do {
            _ = try wineFontLinkUpdates(registry: registry(["Tahoma": ["custom|font"]]), fallbacks: [fallback])
            fatalError("Expected invalid separator to fail")
        } catch WineFontsError.invalidValue {}
        print("Wine font fallback tests passed")
    }
}

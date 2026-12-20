import Foundation

enum LineEnding: String {
    case lf = "LF"
    case crlf = "CRLF"
    case cr = "CR"

    var sequence: String {
        switch self {
        case .lf: return "\n"
        case .crlf: return "\r\n"
        case .cr: return "\r"
        }
    }
}

enum TextEncoding: Equatable {
    case utf8(bom: Bool)
    case utf16LE
    case utf16BE
    case shiftJIS
    case eucJP
    case iso2022JP

    var label: String {
        switch self {
        case .utf8(let bom): return bom ? "UTF-8 (BOM)" : "UTF-8"
        case .utf16LE: return "UTF-16LE"
        case .utf16BE: return "UTF-16BE"
        case .shiftJIS: return "Shift_JIS"
        case .eucJP: return "EUC-JP"
        case .iso2022JP: return "ISO-2022-JP"
        }
    }

    var bom: [UInt8] {
        switch self {
        case .utf8(true): return [0xEF, 0xBB, 0xBF]
        case .utf16LE: return [0xFF, 0xFE]
        case .utf16BE: return [0xFE, 0xFF]
        default: return []
        }
    }

    var foundation: String.Encoding {
        switch self {
        case .utf8: return .utf8
        case .utf16LE: return .utf16LittleEndian
        case .utf16BE: return .utf16BigEndian
        case .shiftJIS: return .shiftJIS
        case .eucJP: return .japaneseEUC
        case .iso2022JP: return .iso2022JP
        }
    }
}

struct TextContent {
    var text: String
    var encoding: TextEncoding
    var lineEnding: LineEnding
}

enum TextCodecError: LocalizedError {
    case notText
    case unknownEncoding
    case cannotEncode(TextEncoding)

    var errorDescription: String? {
        switch self {
        case .notText: return "テキストファイルではないため開けません。"
        case .unknownEncoding: return "文字コードを判別できないため開けません。"
        case .cannotEncode(let encoding): return "\(encoding.label) で表せない文字があるため保存できません。"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .notText: return "画像や実行ファイルなどのバイナリは開けません。"
        case .unknownEncoding: return "UTF-8・UTF-16・Shift_JIS・EUC-JP・ISO-2022-JP に対応しています。"
        case .cannotEncode: return "該当する文字を消すか置き換えてから保存してください。"
        }
    }
}

enum TextCodec {
    static let binaryProbeLength = 8192

    static func decode(_ data: Data) throws -> TextContent {
        let bytes = [UInt8](data)
        let (encoding, body) = try detectEncoding(bytes)
        guard let raw = String(bytes: body, encoding: encoding.foundation) else {
            throw TextCodecError.unknownEncoding
        }
        let lineEnding = detectLineEnding(raw)
        let text = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return TextContent(text: text, encoding: encoding, lineEnding: lineEnding)
    }

    static func encode(_ content: TextContent) throws -> Data {
        var text = content.text
        if content.lineEnding != .lf {
            text = text.replacingOccurrences(of: "\n", with: content.lineEnding.sequence)
        }
        guard let body = text.data(using: content.encoding.foundation, allowLossyConversion: false) else {
            throw TextCodecError.cannotEncode(content.encoding)
        }
        return Data(content.encoding.bom) + body
    }

    static func detectEncoding(_ bytes: [UInt8]) throws -> (TextEncoding, ArraySlice<UInt8>) {
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { return (.utf8(bom: true), bytes.dropFirst(3)) }
        if bytes.starts(with: [0xFF, 0xFE]) { return (.utf16LE, bytes.dropFirst(2)) }
        if bytes.starts(with: [0xFE, 0xFF]) { return (.utf16BE, bytes.dropFirst(2)) }

        if bytes.prefix(binaryProbeLength).contains(0) { throw TextCodecError.notText }

        let all = bytes[...]
        if containsISO2022Escape(bytes), String(bytes: all, encoding: .iso2022JP) != nil {
            return (.iso2022JP, all)
        }
        if String(bytes: all, encoding: .utf8) != nil { return (.utf8(bom: false), all) }
        if String(bytes: all, encoding: .japaneseEUC) != nil { return (.eucJP, all) }
        if String(bytes: all, encoding: .shiftJIS) != nil { return (.shiftJIS, all) }
        throw TextCodecError.unknownEncoding
    }

    static func containsISO2022Escape(_ bytes: [UInt8]) -> Bool {
        guard bytes.count >= 3 else { return false }
        for i in 0..<(bytes.count - 2) where bytes[i] == 0x1B && bytes[i + 1] == 0x24 {
            if bytes[i + 2] == 0x42 || bytes[i + 2] == 0x40 { return true }
        }
        return false
    }

    static func detectLineEnding(_ text: String) -> LineEnding {
        var lf = 0, crlf = 0, cr = 0
        var previousCR = false
        for unit in text.utf16 {
            if unit == 0x0A {
                if previousCR { crlf += 1; cr -= 1 } else { lf += 1 }
                previousCR = false
            } else if unit == 0x0D {
                cr += 1
                previousCR = true
            } else {
                previousCR = false
            }
        }
        if crlf >= lf && crlf >= cr && crlf > 0 { return .crlf }
        if cr > lf { return .cr }
        return .lf
    }
}

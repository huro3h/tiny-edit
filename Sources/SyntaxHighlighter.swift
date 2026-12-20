import AppKit

enum Monokai {
    static let background = NSColor(hex: 0x272822)
    static let foreground = NSColor(hex: 0xF8F8F2)
    static let comment = NSColor(hex: 0x75715E)
    static let string = NSColor(hex: 0xE6DB74)
    static let constant = NSColor(hex: 0xAE81FF)
    static let keyword = NSColor(hex: 0xF92672)
    static let function = NSColor(hex: 0xA6E22E)
    static let type = NSColor(hex: 0x66D9EF)
    static let parameter = NSColor(hex: 0xFD971F)
    static let selection = NSColor(hex: 0x49483E)
    static let cursor = NSColor(hex: 0xF8F8F0)
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

struct Language {
    let name: String
    let regex: NSRegularExpression
    let colors: [NSColor]

    init(_ name: String, caseInsensitive: Bool = false, _ rules: [(String, NSColor)]) {
        self.name = name
        let pattern = rules.map { "(\($0.0))" }.joined(separator: "|")
        var options: NSRegularExpression.Options = [.anchorsMatchLines]
        if caseInsensitive { options.insert(.caseInsensitive) }
        regex = try! NSRegularExpression(pattern: pattern, options: options)
        colors = rules.map { $0.1 }
    }
}

private enum Pattern {
    static let doubleQuoted = #""(?:[^"\\\n]|\\.)*""#
    static let singleQuoted = #"'(?:[^'\\\n]|\\.)*'"#
    static let backtick = #"`(?:[^`\\]|\\.)*`"#
    static let number = #"\b(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"#
    static let hashComment = #"(?<![\w$#{])#.*$"#
    static let lineComment = #"//.*$"#
    static let blockComment = #"/\*[\s\S]*?\*/"#
    static let typeName = #"\b[A-Z][A-Za-z0-9_]*\b"#
    static let functionCall = #"\b[a-z_][A-Za-z0-9_]*(?=\s*\()"#

    static func words(_ list: String) -> String {
        "\\b(?:" + list.split(separator: " ").joined(separator: "|") + ")\\b"
    }
}

enum Languages {
    private static func cLike(_ name: String, keywords: String, constants: String = "true false null nil", extra: [(String, NSColor)] = []) -> Language {
        Language(name, [
            (Pattern.blockComment, Monokai.comment),
            (Pattern.lineComment, Monokai.comment),
        ] + extra + [
            (Pattern.doubleQuoted, Monokai.string),
            (Pattern.singleQuoted, Monokai.string),
            (Pattern.number, Monokai.constant),
            (Pattern.words(constants), Monokai.constant),
            (Pattern.words(keywords), Monokai.keyword),
            (Pattern.typeName, Monokai.type),
            (Pattern.functionCall, Monokai.function),
        ])
    }

    static let swift = cLike("Swift",
        keywords: "import let var func class struct enum protocol extension case default switch if else guard return for in while repeat break continue throw throws try catch do defer init deinit self Self super static private fileprivate internal public open final override mutating lazy weak unowned inout where as is some any async await actor typealias associatedtype subscript get set willSet didSet convenience required optional indirect",
        extra: [(#"@\w+"#, Monokai.function), (#"#\w+"#, Monokai.keyword)])

    static let javaScript = cLike("JavaScript",
        keywords: "import export from as default const let var function return if else for of in while do break continue switch case throw try catch finally new delete typeof instanceof void class extends super this static get set async await yield interface type enum implements private public protected readonly declare namespace keyof",
        constants: "true false null undefined NaN Infinity",
        extra: [(Pattern.backtick, Monokai.string)])

    static let go = cLike("Go",
        keywords: "package import func var const type struct interface map chan go defer select return if else for range switch case default break continue fallthrough goto",
        extra: [(Pattern.backtick, Monokai.string)])

    static let rust = cLike("Rust",
        keywords: "fn let mut const static struct enum trait impl for in while loop if else match return break continue use mod pub crate self Self super where as ref move async await dyn unsafe extern type",
        constants: "true false None Some Ok Err")

    static let cFamily = cLike("C",
        keywords: "auto break case char const continue default do double else enum extern float for goto if inline int long register return short signed sizeof static struct switch typedef union unsigned void volatile while class namespace template typename public private protected virtual override new delete this using try catch throw final abstract interface extends implements package import val var fun object when is in",
        constants: "true false null nullptr NULL",
        extra: [(#"^\s*#\s*\w+"#, Monokai.keyword), (#"@\w+"#, Monokai.function)])

    static let python = Language("Python", [
        (#"(?:[rbuRBU]|[fF][rR]?)?"""[\s\S]*?""""#, Monokai.string),
        (#"(?:[rbuRBU]|[fF][rR]?)?'''[\s\S]*?'''"#, Monokai.string),
        (#"#.*$"#, Monokai.comment),
        (#"(?:[rbuRBU]|[fF][rR]?)?"# + Pattern.doubleQuoted, Monokai.string),
        (#"(?:[rbuRBU]|[fF][rR]?)?"# + Pattern.singleQuoted, Monokai.string),
        (#"^\s*@[\w.]+"#, Monokai.function),
        (Pattern.number, Monokai.constant),
        (Pattern.words("True False None"), Monokai.constant),
        (#"(?<=\bdef\s)\w+|(?<=\bclass\s)\w+"#, Monokai.function),
        (Pattern.words("and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield match case"), Monokai.keyword),
        (Pattern.words("self cls print len range str int float list dict set tuple bool open isinstance super"), Monokai.type),
        (Pattern.functionCall, Monokai.function),
    ])

    static let ruby = Language("Ruby", [
        (#"^=begin[\s\S]*?^=end"#, Monokai.comment),
        (#"#(?!\{).*$"#, Monokai.comment),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (#"(?<![\w:]):[A-Za-z_]\w*[?!]?|\b[A-Za-z_]\w*:(?=\s)"#, Monokai.constant),
        (#"@@?\w+|\$\w+"#, Monokai.parameter),
        (Pattern.number, Monokai.constant),
        (Pattern.words("true false nil"), Monokai.constant),
        (#"(?<=\bdef\s)(?:self\.)?\w+[?!=]?"#, Monokai.function),
        (Pattern.words("alias and begin break case class def defined do else elsif end ensure for if in module next not or redo rescue retry return self super then undef unless until when while yield require require_relative attr_reader attr_writer attr_accessor private protected public raise"), Monokai.keyword),
        (Pattern.typeName, Monokai.type),
    ])

    static let shell = Language("Shell", [
        (Pattern.hashComment, Monokai.comment),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (#"\$\{[^}\n]*\}|\$\([^)\n]*\)|\$[A-Za-z_]\w*|\$[0-9@#?*!$-]"#, Monokai.parameter),
        (Pattern.words("if then else elif fi for in do done while until case esac function select return break continue local export readonly declare unset shift source alias"), Monokai.keyword),
        (Pattern.words("echo printf cd pwd test read exit eval exec set trap true false"), Monokai.type),
        (#"(?<=\s)--?[A-Za-z][\w-]*"#, Monokai.parameter),
        (Pattern.number, Monokai.constant),
        (#"^\s*[A-Za-z_][\w-]*(?=\s*\(\)\s*\{?)"#, Monokai.function),
    ])

    static let dockerfile = Language("Dockerfile", caseInsensitive: true, [
        (#"^\s*#.*$"#, Monokai.comment),
        (#"^\s*(?:FROM|RUN|CMD|LABEL|MAINTAINER|EXPOSE|ENV|ADD|COPY|ENTRYPOINT|VOLUME|USER|WORKDIR|ARG|ONBUILD|STOPSIGNAL|HEALTHCHECK|SHELL)\b"#, Monokai.keyword),
        (#"\bAS\b"#, Monokai.keyword),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (#"\$\{[^}\n]*\}|\$[A-Za-z_]\w*"#, Monokai.parameter),
        (#"(?<=\s)--[\w-]+"#, Monokai.parameter),
        (Pattern.number, Monokai.constant),
    ])

    static let json = Language("JSON", [
        (Pattern.blockComment, Monokai.comment),
        (Pattern.lineComment, Monokai.comment),
        (Pattern.doubleQuoted + #"(?=\s*:)"#, Monokai.keyword),
        (Pattern.doubleQuoted, Monokai.string),
        (#"-?"# + Pattern.number, Monokai.constant),
        (Pattern.words("true false null"), Monokai.constant),
    ])

    static let yaml = Language("YAML", [
        (Pattern.hashComment, Monokai.comment),
        (#"^\s*(?:-\s+)?(?:"[^"\n]*"|'[^'\n]*'|[^\s#:'"][^#:\n]*?)(?=\s*:(?:\s|$))"#, Monokai.keyword),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (#"^(?:---|\.\.\.)\s*$"#, Monokai.comment),
        (#"[&*][\w-]+"#, Monokai.parameter),
        (#"!!?\w+"#, Monokai.type),
        (Pattern.words("true false null yes no on off True False Null Yes No On Off"), Monokai.constant),
        (#"-?"# + Pattern.number, Monokai.constant),
    ])

    static let ini = Language("INI", [
        (#"^\s*[#;].*$"#, Monokai.comment),
        (#"^\s*\[[^\]\n]*\]"#, Monokai.function),
        (#"^\s*[\w.\-"']+(?=\s*=)"#, Monokai.keyword),
        (#"""[\s\S]*?"""|'''[\s\S]*?'''"#, Monokai.string),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (Pattern.words("true false"), Monokai.constant),
        (#"-?"# + Pattern.number, Monokai.constant),
        (#"\s#.*$"#, Monokai.comment),
    ])

    static let markdown = Language("Markdown", [
        (#"^\s*(?:```|~~~)[\s\S]*?^\s*(?:```|~~~)\s*$"#, Monokai.function),
        (#"`[^`\n]+`"#, Monokai.string),
        (#"^#{1,6}\s.*$"#, Monokai.keyword),
        (#"^\s*>.*$"#, Monokai.comment),
        (#"<!--[\s\S]*?-->"#, Monokai.comment),
        (#"!?\[[^\]\n]*\]\([^)\n]*\)"#, Monokai.type),
        (#"\*\*[^*\n]+\*\*|__[^_\n]+__"#, Monokai.parameter),
        (#"(?<![*\w])\*[^*\n]+\*(?!\*)|(?<![_\w])_[^_\n]+_(?!_)"#, Monokai.parameter),
        (#"^\s*(?:[-*+]|\d+\.)(?=\s)"#, Monokai.constant),
        (#"^(?:-{3,}|\*{3,}|_{3,})\s*$"#, Monokai.comment),
    ])

    static let markup = Language("Markup", [
        (#"<!--[\s\S]*?-->"#, Monokai.comment),
        (#"<!\[CDATA\[[\s\S]*?\]\]>"#, Monokai.string),
        (#"<[!?][^>\n]*>"#, Monokai.comment),
        (#"</?[\w:.-]+"#, Monokai.keyword),
        (#"\b[\w:.-]+(?=\s*=)"#, Monokai.function),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (#"&#?\w+;"#, Monokai.constant),
        (#"/?>"#, Monokai.keyword),
    ])

    static let css = Language("CSS", [
        (Pattern.blockComment, Monokai.comment),
        (#"(?<![:\w])//.*$"#, Monokai.comment),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
        (#"@[\w-]+"#, Monokai.keyword),
        (#"\$[\w-]+|--[\w-]+"#, Monokai.parameter),
        (#"[\w-]+(?=\s*:[^:{;\n]*[;}\n])"#, Monokai.type),
        (#"#[0-9a-fA-F]{3,8}\b"#, Monokai.constant),
        (#"-?\d*\.?\d+(?:px|em|rem|%|vh|vw|s|ms|deg|fr|pt|ch)?\b"#, Monokai.constant),
        (#"!important"#, Monokai.keyword),
        (#"[.#][A-Za-z_][\w-]*"#, Monokai.function),
    ])

    static let make = Language("Makefile", [
        (Pattern.hashComment, Monokai.comment),
        (#"^\s*(?:ifeq|ifneq|ifdef|ifndef|else|endif|include|-include|define|endef|export|override)\b"#, Monokai.keyword),
        (#"^[^\s:#=][^:#=\n]*(?=:(?!=))"#, Monokai.function),
        (#"\$\([^)\n]*\)|\$\{[^}\n]*\}|\$[@<^?*%]"#, Monokai.parameter),
        (#"^\s*[\w.-]+(?=\s*[:+?]?=)"#, Monokai.type),
        (Pattern.doubleQuoted, Monokai.string),
        (Pattern.singleQuoted, Monokai.string),
    ])

    static let hashComments = Language("Comments", [
        (#"^\s*#.*$"#, Monokai.comment),
        (#"^\s*!.*$"#, Monokai.keyword),
    ])

    static func detect(fileName: String) -> Language? {
        let name = fileName.lowercased()
        let ext = (name as NSString).pathExtension

        switch name {
        case "dockerfile", "containerfile": return dockerfile
        case "makefile", "gnumakefile": return make
        case "gemfile", "rakefile", "podfile", "brewfile", "fastfile", "vagrantfile": return ruby
        case ".gitignore", ".dockerignore", ".npmignore", ".gitattributes", "codeowners": return hashComments
        case ".zshrc", ".bashrc", ".bash_profile", ".zprofile", ".profile", ".zshenv", ".envrc", ".env": return shell
        case ".gitconfig", ".editorconfig", ".npmrc": return ini
        default: break
        }
        if name.hasPrefix("dockerfile.") || ext == "dockerfile" { return dockerfile }
        if name.hasPrefix(".env.") { return shell }

        switch ext {
        case "swift": return swift
        case "js", "mjs", "cjs", "jsx", "ts", "tsx", "mts", "cts": return javaScript
        case "go": return go
        case "rs": return rust
        case "c", "h", "cc", "cpp", "cxx", "hpp", "m", "mm", "java", "kt", "kts", "cs", "scala", "dart", "php": return cFamily
        case "py", "pyw": return python
        case "rb", "rake", "gemspec", "ru": return ruby
        case "sh", "bash", "zsh", "fish", "command": return shell
        case "json", "jsonc", "json5", "jsonl", "ndjson", "webmanifest": return json
        case "yml", "yaml": return yaml
        case "toml", "ini", "cfg", "conf", "properties": return ini
        case "md", "markdown", "mdx": return markdown
        case "html", "htm", "xml", "plist", "svg", "xhtml", "vue", "erb": return markup
        case "css", "scss", "sass", "less": return css
        case "mk": return make
        default: return nil
        }
    }
}

enum SyntaxHighlighter {
    static let maxLength = 300_000

    static func apply(_ language: Language?, to storage: NSTextStorage) {
        let full = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.addAttribute(.foregroundColor, value: Monokai.foreground, range: full)
        if let language, storage.length <= maxLength {
            let string = storage.string
            language.regex.enumerateMatches(in: string, range: full) { match, _, _ in
                guard let match else { return }
                for i in 1..<match.numberOfRanges where match.range(at: i).location != NSNotFound {
                    storage.addAttribute(.foregroundColor, value: language.colors[i - 1], range: match.range(at: i))
                    break
                }
            }
        }
        storage.endEditing()
    }
}

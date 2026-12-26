import AppKit

package enum Highlight {
    static let aliases = [
        "py": "python",
        "python3": "python",
        "javascript": "js",
        "jsx": "js",
        "mjs": "js",
        "cjs": "js",
        "ts": "js",
        "typescript": "js",
        "tsx": "js",
        "jsonc": "json",
        "json5": "json",
        "jsonl": "json",
        "sh": "bash",
        "shell": "bash",
        "zsh": "bash",
        "console": "bash",
        "shellscript": "bash",
        "command": "bash",
        "xml": "html",
        "svg": "html",
        "vue": "html",
        "htm": "html",
        "plist": "html",
        "scss": "css",
        "less": "css",
        "yml": "yaml",
        "toml": "yaml",
        "ini": "yaml",
        "patch": "diff",
        "c": "clike",
        "h": "clike",
        "cpp": "clike",
        "cc": "clike",
        "hpp": "clike",
        "go": "clike",
        "rust": "clike",
        "rs": "clike",
        "java": "clike",
        "kotlin": "clike",
        "kt": "clike",
        "swift": "clike",
        "cs": "clike",
        "csharp": "clike",
        "scala": "clike",
        "dart": "clike",
        "php": "clike",
    ]
    package static let rules: [String: [(String,String)]] = [
        "python": [
            ("com", ##"#.*"##),
            ("str", ##"\b[rRbBfFuU]{0,2}(?:"""[\s\S]*?"""|'''[\s\S]*?'''|"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')"##),
            ("meta", ##"@[\w.]+"##),
            ("kw", ##"\b(?:and|as|assert|async|await|break|class|continue|def|del|elif|else|except|finally|for|from|global|if|import|in|is|lambda|nonlocal|not|or|pass|raise|return|try|while|with|yield|match|case)\b"##),
            ("lit", ##"\b(?:None|True|False|self|cls)\b"##),
            ("builtin", ##"\b(?:print|len|range|dict|list|set|tuple|str|int|float|bool|open|isinstance|super|enumerate|zip|map|filter|sorted|min|max|sum|any|all|type|repr|hasattr|getattr|setattr)\b"##),
            ("num", ##"\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"##),
            ("fn", ##"\b[A-Za-z_$][\w$]*(?=\s*\()"##),
        ],
        "js": [
            ("com", ##"\/\/.*|\/\*[\s\S]*?\*\/"##),
            ("str", ##""(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|\x60(?:[^\x60\\]|\\.)*\x60"##),
            ("kw", ##"\b(?:const|let|var|function|return|if|else|for|while|do|break|continue|new|class|extends|import|export|from|default|async|await|try|catch|finally|throw|typeof|instanceof|in|of|switch|case|delete|void|yield|static|get|set|interface|type|enum|implements|readonly|private|public|protected|as|satisfies|declare|namespace|keyof)\b"##),
            ("lit", ##"\b(?:this|super|null|undefined|true|false|NaN|Infinity)\b"##),
            ("builtin", ##"\b(?:console|window|document|Object|Array|String|Number|Boolean|Promise|Map|Set|JSON|Math|Date|Error|RegExp|require|module)\b"##),
            ("num", ##"\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"##),
            ("fn", ##"\b[A-Za-z_$][\w$]*(?=\s*\()"##),
        ],
        "json": [
            ("attr", ##""(?:[^"\\\n]|\\.)*"(?=\s*:)"##),
            ("str", ##""(?:[^"\\\n]|\\.)*""##),
            ("lit", ##"\b(?:true|false|null)\b"##),
            ("num", ##"-?\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b"##),
        ],
        "bash": [
            ("com", ##"(?<=^|\s)#.*"##),
            ("str", ##""(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'"##),
            ("var", ##"\$\{[^}\n]*\}|\$[\w@#?*!$-]"##),
            ("kw", ##"\b(?:if|then|else|elif|fi|for|in|do|done|while|until|case|esac|function|return|export|local|readonly|declare|set|unset|source|exit)\b"##),
            ("attr", ##"(?<=\s)--?[A-Za-z][\w-]*"##),
            ("fn", ##"(?<=^\s{0,32}|[|;&(]\s{0,32}|\b(?:sudo|then|do|else|exec|xargs)\s{1,32})[A-Za-z_./~][\w./~+-]*"##),
            ("num", ##"(?<=\s)\d+\b"##),
        ],
        "html": [
            ("com", ##"<!--[\s\S]*?-->"##),
            ("meta", ##"<![A-Za-z][^>]*>"##),
            ("tag", ##"<\/?[A-Za-z][\w:-]*|\/?>"##),
            ("attr", ##"(?<=\s)[A-Za-z_:@][\w:.-]*(?=\s*=)"##),
            ("str", ##""(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'"##),
        ],
        "css": [
            ("com", ##"\/\*[\s\S]*?\*\/"##),
            ("str", ##""(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'"##),
            ("kw", ##"@[\w-]+|!important"##),
            ("attr", ##"(?<=[{;\s])-{0,2}[A-Za-z][\w-]*(?=\s*:(?!:))"##),
            ("num", ##"#[\da-fA-F]{3,8}\b|-?\b\d+(?:\.\d+)?(?:px|em|rem|%|vh|vw|vmin|vmax|s|ms|deg|fr|ch)?\b"##),
            ("fn", ##"\b[\w-]+(?=\()"##),
        ],
        "yaml": [
            ("com", ##"(?<=^|\s)#.*"##),
            ("attr", ##"(?<=^\s{0,32}(?:-\s{1,32})?)[\w.$/-][\w .$/-]*?(?=\s{0,32}:(?:\s|$))"##),
            ("str", ##""(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'"##),
            ("lit", ##"\b(?:true|false|null|yes|no|on|off)\b"##),
            ("num", ##"\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"##),
        ],
        "sql": [
            ("com", ##"--.*|\/\*[\s\S]*?\*\/"##),
            ("str", ##"'(?:[^'\\\n]|\\.)*'"##),
            ("kw", ##"(?:\b(?:select|from|where|insert|into|update|delete|join|left|right|inner|outer|full|cross|on|group|by|order|limit|offset|create|table|view|index|drop|alter|add|column|values|set|and|or|not|null|is|as|distinct|having|union|all|exists|in|between|like|case|when|then|else|end|primary|key|foreign|references|default|with|returning|begin|commit|rollback|asc|desc)\b)"##),
            ("num", ##"\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"##),
            ("fn", ##"\b[A-Za-z_$][\w$]*(?=\s*\()"##),
        ],
        "clike": [
            ("type", ##"\b[A-Z][A-Za-z0-9_]+\b"##),
            ("com", ##"\/\/.*|\/\*[\s\S]*?\*\/"##),
            ("meta", ##"^\s*#\s*\w+.*"##),
            ("str", ##""(?:[^"\\\n]|\\.)*"|\x60(?:[^\x60\\]|\\.)*\x60|'(?:[^'\\\n]|\\.){1,2}'"##),
            ("kw", ##"\b(?:func|fn|let|mut|pub|struct|impl|enum|trait|use|mod|crate|package|import|type|interface|return|if|else|for|while|loop|match|switch|case|default|break|continue|go|defer|chan|map|var|const|static|class|public|private|protected|void|int|uint|float|double|char|bool|long|short|byte|string|new|delete|where|async|await|move|ref|dyn|extends|implements|final|override|virtual|namespace|using|include|typedef|unsafe|throws|throw|try|catch|finally|guard|val|fun|object|when)\b"##),
            ("lit", ##"\b(?:nil|null|None|Some|Ok|Err|true|false|self|Self|this|super)\b"##),
            ("num", ##"\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"##),
            ("fn", ##"\b[A-Za-z_$][\w$]*(?=\s*\()"##),
        ],
        "diff": [
            ("meta", ##"^(?:@@.*|diff .*|index .*|\+\+\+ .*|--- .*)"##),
            ("ins", ##"^\+.*"##),
            ("del", ##"^-.*"##),
        ],
    ]
    package static let compiled = rules.mapValues { rules in
        try? NSRegularExpression(pattern: rules.map { "(" + $0.1 + ")" }.joined(separator: "|"), options: .anchorsMatchLines)
    }
    static func apply(_ value: NSMutableAttributedString, language: String) {
        guard value.length <= 100000 else { return }
        var key = aliases[language.lowercased()] ?? language.lowercased()
        if ["","txt","text","plain"].contains(key) {
            let s = value.string.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.hasPrefix("{") || s.hasPrefix("[") { key = "json" }
            else if s.hasPrefix("<") { key = "html" }
            else if s.range(of: #"(?m)^(diff |@@ |--- )"#,options:.regularExpression) != nil { key = "diff" }
            else if s.range(of: #"(?m)^\s*(def |from |import |class )"#,options:.regularExpression) != nil { key = "python" }
            else if s.range(of: #"(?m)^\s*(const |let |function |export )"#,options:.regularExpression) != nil { key = "js" }
            else { key = "bash" }
        }
        guard let patterns = rules[key], let regex = compiled[key] ?? nil else { return }
        regex.enumerateMatches(in: value.string, range: NSRange(location: 0, length: value.length)) { m,_,_ in
            guard let m else { return }
            for i in patterns.indices where m.range(at: i+1).location != NSNotFound {
                value.addAttribute(.foregroundColor, value: Theme.palette[patterns[i].0] ?? NSColor.systemBlue, range: m.range)
                break
            }
        }
    }
}

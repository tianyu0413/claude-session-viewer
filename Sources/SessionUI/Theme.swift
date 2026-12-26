import SwiftUI

extension NSColor {
    static func rgb(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16)/255, green: CGFloat((hex >> 8) & 255)/255,
                blue: CGFloat(hex & 255)/255, alpha: 1)
    }

    static func adaptive(_ light: Int, _ dark: Int) -> NSColor {
        night(rgb(light), dark)
    }

    static func night(_ light: NSColor, _ dark: Int) -> NSColor {
        let shade = rgb(dark)
        return NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? shade : light
        }
    }

    static let paper = adaptive(0xfaf9f5,0x262624)
    static let panel = adaptive(0xf1f0eb,0x1f1e1d)
    static let coral = adaptive(0xb7492e,0xf59375)
    static let ink = adaptive(0x282724,0xece9e1)
    static let codeBorder: NSColor = .night(.labelColor.withAlphaComponent(0.13),0x3a3936)
    static let inlineFill: NSColor = .adaptive(0xedeae3,0x1f1e1d)
    static let bubbleFill: NSColor = .adaptive(0xeceae4,0x141413)
    static let codeFill: NSColor = .adaptive(0xf3f2ee,0x1f1e1d)
    static let failureInk: NSColor = .night(.systemRed,0xe0806a)
    static let detailInk: NSColor = .night(.secondaryLabelColor,0xc2c0b6)
    static let codeLabel: NSColor = .night(.secondaryLabelColor,0x9a988f)
    static let tableBorder: NSColor = .night(.separatorColor,0x3a3936)
    static let tableHeader: NSColor = .night(.quaternarySystemFill,0x1f1e1d)
    static let webLink: NSColor = .night(.linkColor,0xd97757)
    static let endMark: NSColor = NSColor(srgbRed:0.87,green:0.47,blue:0.32,alpha:1)
}

struct Theme {
    static let palette: [String:NSColor] = [
        "type": .adaptive(0x175b7b,0xc3a3e6), "kw": .adaptive(0x8c369a,0xe08a6b),
        "lit": .night(.systemOrange,0xe0b56b), "str": .adaptive(0xa74236,0xa8c58b),
        "com": .night(.secondaryLabelColor,0x8f8c83), "fn": .adaptive(0x215b82,0x8cb4e0),
        "builtin": .night(.systemTeal,0xc3a3e6), "num": .adaptive(0x935313,0xe0b56b),
        "key": .night(.systemBlue,0xe6c27a), "var": .night(.systemBlue,0xc3a3e6),
        "meta": .night(.systemIndigo,0xa6a39a), "ins": .night(.systemGreen,0xa8d39b),
        "del": .night(.systemRed,0xf0a090), "tag": .night(.systemPurple,0xe08a6b),
        "attr": .night(.systemTeal,0xe6c27a)
    ]
    let appearance: ColorScheme
    var activeFill: Color {
        appearance == .dark ? Color(nsColor:.rgb(0x3a3935)) : .primary.opacity(0.105)
    }
    var hoverFill: Color {
        appearance == .dark ? Color(nsColor:.rgb(0x2f2e2b)) : .primary.opacity(0.055)
    }
    var modeFill: Color { appearance == .dark ? activeFill : .primary.opacity(0.11) }
    static let searchFill = Color.primary.opacity(0.07)
    static let projectDot = LinearGradient(colors:[Color(red:0.71,green:0.49,blue:0.46),
        Color(red:0.37,green:0.25,blue:0.27)],startPoint:.topTrailing,endPoint:.bottomLeading)
}

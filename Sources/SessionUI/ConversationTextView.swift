import AppKit

extension NSAttributedString.Key {
    static let surface = NSAttributedString.Key("SessionViewer.surface")
}

// Keep a single native text selection and find range. Decorations live behind
// the glyphs, so they follow wrapping, font changes and the user's selection.
final class ConversationTextView: NSTextView {
    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let manager = layoutManager, let container = textContainer,
              let storage = textStorage, storage.length > 0 else { return }
        let origin = textContainerOrigin
        let visible = rect.insetBy(dx:0,dy:-24).offsetBy(dx:-origin.x,dy:-origin.y)
        let glyphs = manager.glyphRange(forBoundingRect:visible,in:container)
        let chars = manager.characterRange(forGlyphRange:glyphs,actualGlyphRange:nil)
        var i = chars.location
        while i < NSMaxRange(chars) && i < storage.length {
            var run = NSRange()
            let kind = storage.attribute(.surface,at:i,longestEffectiveRange:&run,
                                         in:NSRange(location:0,length:storage.length)) as? String
            i = NSMaxRange(run)
            guard let kind else { continue }
            let range = manager.glyphRange(forCharacterRange:run,actualCharacterRange:nil)
            guard range.length > 0 else { continue }
            let top = manager.lineFragmentUsedRect(forGlyphAt:range.location,effectiveRange:nil)
            let bottom = manager.lineFragmentUsedRect(forGlyphAt:NSMaxRange(range)-1,effectiveRange:nil)
            func paint(_ frame: NSRect, radius: CGFloat, color: NSColor, border: Bool = false) {
                let path = NSBezierPath(roundedRect:frame.offsetBy(dx:origin.x,dy:origin.y),xRadius:radius,yRadius:radius)
                color.setFill()
                path.fill()
                if border {
                    NSColor.codeBorder.setStroke()
                    path.lineWidth = 0.8
                    path.stroke()
                }
            }
            if kind == "inline" {
                manager.enumerateLineFragments(forGlyphRange:range) { _,_,_,line,_ in
                    let bounds = manager.boundingRect(forGlyphRange:NSIntersectionRange(range,line),in:container)
                    paint(bounds.insetBy(dx:-2,dy:0),radius:4,color:.inlineFill)
                }
            } else if kind.hasPrefix("user") {
                var left = top.minX
                manager.enumerateLineFragments(forGlyphRange:range) { _,used,_,_,_ in left = min(left,used.minX) }
                let x = max(0,left-15)
                paint(NSRect(x:x,y:top.minY-10,width:container.size.width-x,height:bottom.maxY-top.minY+20),
                      radius:15,color:.bubbleFill)
            } else {
                paint(NSRect(x:0,y:top.minY-11,width:container.size.width,height:bottom.maxY-top.minY+24),
                      radius:11,color:.codeFill,border:true)
            }
        }
    }
}

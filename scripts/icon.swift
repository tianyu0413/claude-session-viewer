import AppKit

for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        let transform = NSAffineTransform()
        transform.scale(by:CGFloat(n)/1024)
        transform.concat()
        func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat) -> NSBezierPath {
            NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)
        }
        let tile = rect(100,100,824,824,188)
        NSGradient(starting:NSColor(srgbRed:0.17,green:0.73,blue:0.77,alpha:1),
                   ending:NSColor(srgbRed:0.1,green:0.28,blue:0.72,alpha:1))!.draw(in:tile,angle:-70)
        NSColor.white.withAlphaComponent(0.35).setFill()
        rect(268,365,517,384,95).fill()
        NSColor.white.setFill()
        rect(225,308,511,385,90).fill()
        let tail = NSBezierPath()
        tail.move(to:NSPoint(x:315,y:335))
        tail.line(to:NSPoint(x:315,y:229))
        tail.line(to:NSPoint(x:450,y:335))
        tail.fill()
        NSColor(srgbRed:0.12,green:0.43,blue:0.71,alpha:1).setFill()
        rect(315,530,330,47,23).fill()
        rect(315,427,226,47,23).fill()
        NSGraphicsContext.current = nil
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/AppIcon.iconset/"+name))
    }
}

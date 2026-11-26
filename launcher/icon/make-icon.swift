import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
ctx.addPath(CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil))
ctx.clip()
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [NSColor(red: 0.55, green: 0.12, blue: 0.10, alpha: 1).cgColor,
                                   NSColor(red: 0.30, green: 0.05, blue: 0.05, alpha: 1).cgColor] as CFArray,
                          locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

let gold = NSColor(red: 0.93, green: 0.74, blue: 0.30, alpha: 1)
gold.setFill()
let wallTop: CGFloat = 560
NSBezierPath(rect: NSRect(x: 230, y: 300, width: 564, height: wallTop - 300)).fill()
for i in 0..<5 {
  NSBezierPath(rect: NSRect(x: 230 + CGFloat(i) * 123, y: wallTop, width: 72, height: 78)).fill()
}
NSColor(red: 0.30, green: 0.05, blue: 0.05, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 452, y: 300, width: 120, height: 170), xRadius: 60, yRadius: 60).fill()
NSBezierPath(rect: NSRect(x: 452, y: 300, width: 120, height: 100)).fill()

let text = NSAttributedString(string: "AOE", attributes: [
  .font: NSFont.systemFont(ofSize: 170, weight: .heavy),
  .foregroundColor: gold,
  .kern: 12,
])
let ts = text.size()
text.draw(at: NSPoint(x: (size - ts.width) / 2, y: 680))

image.unlockFocus()
let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

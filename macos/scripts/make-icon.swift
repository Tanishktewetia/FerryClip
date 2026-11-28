// Renders the 1024px app icon: FerryClip logo on a dark rounded plate. Usage: swift make-icon.swift <logo.png> <out.png>
import AppKit
let args = CommandLine.arguments
guard args.count == 3, let logo = NSImage(contentsOfFile: args[1]) else { fatalError("usage: make-icon <logo.png> <out.png>") }
let size = 1024.0
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let plate = NSRect(x: 100, y: 100, width: 824, height: 824)   // Apple icon grid: 824pt plate inside 1024 canvas
let path = NSBezierPath(roundedRect: plate, xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(srgbRed: 0.16, green: 0.18, blue: 0.21, alpha: 1), ending: NSColor(srgbRed: 0.08, green: 0.09, blue: 0.11, alpha: 1))!.draw(in: path, angle: -90)
let inset = plate.insetBy(dx: 120, dy: 120)
let aspect = logo.size.width / logo.size.height
var target = inset
if aspect > 1 { target.size.height = inset.width / aspect; target.origin.y = inset.midY - target.height / 2 }
else { target.size.width = inset.height * aspect; target.origin.x = inset.midX - target.width / 2 }
logo.draw(in: target)
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))

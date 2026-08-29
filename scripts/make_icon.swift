import AppKit

let iconsetPath = "AppIcon.iconset"

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let corner = size * 0.22
    let bgPath = NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner)
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.30, green: 0.42, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.42, green: 0.20, blue: 0.86, alpha: 1.0)
    ])
    gradient?.draw(in: bgPath, angle: -60)

    // A 2x2 grid of rounded cards -- a browsable index of projects.
    let gap = size * 0.06
    let cardSize = (size * 0.62 - gap) / 2
    let originX = size * 0.19
    let originY = size * 0.19

    func card(col: Int, row: Int, alpha: CGFloat, highlighted: Bool) {
        let x = originX + CGFloat(col) * (cardSize + gap)
        let y = originY + CGFloat(row) * (cardSize + gap)
        let r = NSRect(x: x, y: y, width: cardSize, height: cardSize)
        let path = NSBezierPath(roundedRect: r, xRadius: size * 0.05, yRadius: size * 0.05)
        NSColor.white.withAlphaComponent(alpha).setFill()
        path.fill()
        if highlighted {
            NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.35, alpha: 0.95).setStroke()
            path.lineWidth = size * 0.018
            path.stroke()
        }
    }

    card(col: 0, row: 1, alpha: 0.55, highlighted: false)
    card(col: 1, row: 1, alpha: 0.70, highlighted: false)
    card(col: 0, row: 0, alpha: 0.85, highlighted: false)
    card(col: 1, row: 0, alpha: 0.97, highlighted: true)

    image.unlockFocus()
    return image
}

try? FileManager.default.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func save(_ image: NSImage, name: String) {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { return }
    let url = URL(fileURLWithPath: "\(iconsetPath)/\(name)")
    try? png.write(to: url)
}

let mapping: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

for (name, px) in mapping {
    let img = drawIcon(size: CGFloat(px))
    save(img, name: name)
}
print("done")

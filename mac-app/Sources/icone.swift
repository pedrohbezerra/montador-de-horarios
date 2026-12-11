// Desenha o ícone do app (um quadro de horários) em todos os tamanhos do .iconset.
import Cocoa

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let inset = s * 0.09
    let body = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let r = s * 0.2
    NSColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1).setFill()
    NSBezierPath(roundedRect: body, xRadius: r, yRadius: r).fill()
    // faixa superior
    let headH = body.height * 0.24
    let head = NSBezierPath(roundedRect: NSRect(x: body.minX, y: body.maxY - headH, width: body.width, height: headH), xRadius: r, yRadius: r)
    NSColor(red: 0.14, green: 0.28, blue: 0.77, alpha: 1).setFill()
    head.fill()
    NSRect(x: body.minX, y: body.maxY - headH, width: body.width, height: headH / 2).fill()
    // grade de aulas
    let hues: [CGFloat] = [0.61, 0.02, 0.39, 0.08, 0.71, 0.53, 0.92, 0.31, 0.15, 0.61, 0.46, 0.02, 0.80, 0.39, 0.57]
    let cols = 5, rows = 3
    let gx = body.minX + body.width * 0.1, gy = body.minY + body.height * 0.1
    let gw = body.width * 0.8, gh = body.height * 0.56
    let gap = s * 0.022
    let cw = (gw - gap * CGFloat(cols - 1)) / CGFloat(cols), ch = (gh - gap * CGFloat(rows - 1)) / CGFloat(rows)
    for row in 0..<rows {
        for col in 0..<cols {
            let i = row * cols + col
            let rect = NSRect(x: gx + CGFloat(col) * (cw + gap), y: gy + CGFloat(rows - 1 - row) * (ch + gap), width: cw, height: ch)
            NSColor(hue: hues[i], saturation: 0.55, brightness: 0.93, alpha: 1).setFill()
            NSBezierPath(roundedRect: rect, xRadius: s * 0.025, yRadius: s * 0.025).fill()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try! draw(size).write(to: URL(fileURLWithPath: "\(out)/icon_\(size)x\(size).png"))
    try! draw(size * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(size)x\(size)@2x.png"))
}

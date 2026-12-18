// Wakey preview tool: draws the faces, the switch fade, the app icon, the Help window and a stand-in for the
// right-click menu into PNG files, all off screen. No window is ever shown, nothing goes into the menu bar or
// the Dock. Built and run by preview.sh (copied to main.swift there, so top-level code is allowed).
// From the app it uses only awakeIcon, sleepIcon and makeHelpAlert() (plus blendedFace() when preview.sh
// says it is there), so the same tool also draws an older version of Wakey (WAKEY_SRC in preview.sh).
// Arguments: <output folder> <menu rows file> <AppIcon.icns>. Prints each file it writes.
import AppKit

// ---- Helpers ----

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("wakey-preview: \(message)\n".utf8))
    exit(1)
}

/// The two backgrounds the faces are drawn on: a light and a dark menu bar.
struct Look {
    let name: String
    let background: NSColor
    let text: NSColor
    static let light = Look(name: "Light menu bar", background: NSColor(white: 0.93, alpha: 1), text: NSColor(white: 0.12, alpha: 1))
    static let dark = Look(name: "Dark menu bar", background: NSColor(white: 0.14, alpha: 1), text: NSColor(white: 0.92, alpha: 1))
    static let both = [light, dark]
}

/// A bitmap of `size` points at 2 pixels per point, so the pictures are sharp.
func newBitmap(_ size: NSSize) -> NSBitmapImageRep {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
        fail("couldn't make a \(Int(size.width))x\(Int(size.height)) bitmap")
    }
    rep.size = size
    return rep
}

/// Draws into a new bitmap (origin bottom left, in points) and writes it to `dir/name` as a PNG.
func writePNG(_ name: String, in dir: URL, size: NSSize, _ draw: () -> Void) {
    let size = NSSize(width: ceil(size.width), height: ceil(size.height))
    let rep = newBitmap(size)
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { fail("couldn't draw into a bitmap for \(name)") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    draw()
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else { fail("couldn't turn \(name) into a PNG") }
    let url = dir.appendingPathComponent(name)
    do { try png.write(to: url) } catch { fail("couldn't write \(url.path): \(error.localizedDescription)") }
    print(url.path)
}

func fill(_ rect: NSRect, _ color: NSColor) {
    color.setFill()
    NSBezierPath(rect: rect).fill()
}

/// One line of text. (x, y) is the bottom left of the line; with `width`, the text is centered in it.
func drawText(_ s: String, x: CGFloat, y: CGFloat, font: NSFont, color: NSColor, width: CGFloat? = nil) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let str = s as NSString
    var left = x
    if let width { left += (width - str.size(withAttributes: attrs).width) / 2 }
    str.draw(at: NSPoint(x: left, y: y), withAttributes: attrs)
}

func textWidth(_ s: String, _ font: NSFont) -> CGFloat {
    ceil((s as NSString).size(withAttributes: [.font: font]).width)
}

func lineHeight(_ font: NSFont) -> CGFloat {
    ceil(("Ag" as NSString).size(withAttributes: [.font: font]).height)
}

func drawImage(_ image: NSImage, in rect: NSRect) {
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
}

/// Draws a template image (an SF Symbol) in one color, keeping its shape, the way a menu tints its symbols.
func drawTinted(_ image: NSImage, in rect: NSRect, color: NSColor) {
    guard let cg = NSGraphicsContext.current?.cgContext else { return }
    cg.saveGState()
    cg.beginTransparencyLayer(auxiliaryInfo: nil)
    drawImage(image, in: rect)
    color.setFill()
    rect.fill(using: .sourceIn)   // the color, only where the symbol is
    cg.endTransparencyLayer()
    cg.restoreGState()
}

/// `size` scaled down (never up) to fit `box`, centered in it.
func fit(_ size: NSSize, in box: NSRect) -> NSRect {
    let s = min(1, box.width / max(size.width, 1), box.height / max(size.height, 1))
    let w = size.width * s, h = size.height * s
    return NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
}

func appearance(dark: Bool) -> NSAppearance {
    guard let a = NSAppearance(named: dark ? .darkAqua : .aqua) else { fail("no \(dark ? "dark" : "light") appearance on this Mac") }
    return a
}

// ---- faces.png: both faces, real size and 12x, on a light and a dark menu bar ----

func drawFaces(into dir: URL) {
    let pad: CGFloat = 24, top: CGFloat = 36, big: CGFloat = 216, gap: CGFloat = 24, between: CGFloat = 56, labelH: CGFloat = 18
    let block = 18 + gap + big
    let width = pad + block + between + block + pad
    let stripH = top + big + 12 + labelH + pad
    let faces: [(image: NSImage, name: String)] = [(sleepIcon, "Normal sleep"), (awakeIcon, "Staying awake")]
    writePNG("faces.png", in: dir, size: NSSize(width: width, height: stripH * 2)) {
        for (n, look) in Look.both.enumerated() {
            let strip = NSRect(x: 0, y: stripH * CGFloat(1 - n), width: width, height: stripH)   // light on top
            fill(strip, look.background)
            drawText(look.name, x: pad, y: strip.maxY - 22, font: .systemFont(ofSize: 11), color: look.text.withAlphaComponent(0.6))
            for (i, f) in faces.enumerated() {
                let x = pad + CGFloat(i) * (block + between)
                let bigRect = NSRect(x: x + 18 + gap, y: strip.maxY - top - big, width: big, height: big)
                drawImage(f.image, in: NSRect(x: x, y: (bigRect.midY - 9).rounded(), width: 18, height: 18))
                drawImage(f.image, in: bigRect)
                drawText(f.name, x: x, y: strip.minY + pad, font: .systemFont(ofSize: 13, weight: .medium), color: look.text, width: block)
            }
        }
    }
}

// ---- fade.png: the switch fade in 5 steps (needs blendedFace, new in Version 1.3) ----

#if WAKEY_HAS_BLEND
func drawFade(into dir: URL) {
    let steps: [CGFloat] = [0, 0.25, 0.5, 0.75, 1]
    let pad: CGFloat = 24, top: CGFloat = 48, big: CGFloat = 144, gap: CGFloat = 20, labelH: CGFloat = 16
    let width = pad * 2 + big * CGFloat(steps.count) + gap * CGFloat(steps.count - 1)
    let stripH = top + big + 12 + 18 + 10 + labelH + pad
    writePNG("fade.png", in: dir, size: NSSize(width: width, height: stripH * 2)) {
        for (n, look) in Look.both.enumerated() {
            let strip = NSRect(x: 0, y: stripH * CGFloat(1 - n), width: width, height: stripH)
            fill(strip, look.background)
            drawText("Normal sleep to Staying awake: 5 steps of the 0.2 s fade. \(look.name).", x: pad, y: strip.maxY - 30,
                     font: .systemFont(ofSize: 13, weight: .medium), color: look.text)
            for (i, f) in steps.enumerated() {
                let x = pad + CGFloat(i) * (big + gap)
                let frame = blendedFace(from: sleepIcon, to: awakeIcon, fraction: f)
                let bigY = strip.maxY - top - big
                drawImage(frame, in: NSRect(x: x, y: bigY, width: big, height: big))
                let smallY = bigY - 12 - 18
                drawImage(frame, in: NSRect(x: x + (big - 18) / 2, y: smallY, width: 18, height: 18))
                drawText("\(Int((f * 100).rounded()))%", x: x, y: smallY - 10 - labelH, font: .systemFont(ofSize: 12), color: look.text, width: big)
            }
        }
    }
}
#endif

// ---- app-icon.png: the app icon at 256 pt on light and dark ----

func drawAppIcon(_ icon: NSImage, into dir: URL) {
    let pad: CGFloat = 32, side: CGFloat = 256
    let half = side + pad * 2
    writePNG("app-icon.png", in: dir, size: NSSize(width: half * 2, height: half)) {
        for (n, look) in Look.both.enumerated() {
            fill(NSRect(x: CGFloat(n) * half, y: 0, width: half, height: half), look.background)
            drawImage(icon, in: NSRect(x: CGFloat(n) * half + pad, y: pad, width: side, height: side))
        }
    }
}

// ---- help-light.png / help-dark.png: the Help alert, laid out and drawn off screen ----

func drawHelp(dark: Bool, icon: NSImage, into dir: URL) {
    let theme = appearance(dark: dark)
    let alert = makeHelpAlert()
    alert.icon = icon   // the real app shows its own icon here; this tool has none
    alert.window.appearance = theme
    alert.layout()      // lays the window out; it is never shown
    guard let view = alert.window.contentView else { fail("the Help alert has no content view") }
    let bounds = view.bounds
    guard bounds.width >= 1, bounds.height >= 1 else { fail("the Help alert laid out empty") }
    let shotSize = NSSize(width: ceil(bounds.width), height: ceil(bounds.height))
    let rep = newBitmap(shotSize)
    theme.performAsCurrentDrawingAppearance { view.cacheDisplay(in: bounds, to: rep) }
    let shot = NSImage(size: shotSize)
    shot.addRepresentation(rep)
    let m: CGFloat = 32
    writePNG(dark ? "help-dark.png" : "help-light.png", in: dir,
             size: NSSize(width: shotSize.width + m * 2, height: shotSize.height + m * 2)) {
        theme.performAsCurrentDrawingAppearance {
            fill(NSRect(x: 0, y: 0, width: shotSize.width + m * 2, height: shotSize.height + m * 2),
                 dark ? NSColor(white: 0.08, alpha: 1) : NSColor(white: 0.80, alpha: 1))
            let window = NSRect(x: m, y: m, width: shotSize.width, height: shotSize.height)
            let shape = NSBezierPath(roundedRect: window, xRadius: 12, yRadius: 12)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.5 : 0.25)
            shadow.shadowBlurRadius = 16
            shadow.shadowOffset = NSSize(width: 0, height: -6)
            shadow.set()
            NSColor.windowBackgroundColor.setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            drawImage(shot, in: window)
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}

// ---- menu-light.png / menu-dark.png: a stand-in for the right-click menu, drawn from a row list ----
// A real NSMenu can't be drawn without opening it on screen, so this draws one the way the system lays it out.
// Rows file: one row per line, fields split by "|":  kind|title|subtitle|symbol|checked|enabled|key
//   kind: row or sep. checked: on, off or mixed. enabled: yes or no. key: a shortcut such as ⌘Q (optional).
//   Empty fields take the default (no subtitle, no symbol, off, yes, no key). "#" starts a comment line.

struct MenuRow {
    var separator: Bool
    var title = ""
    var subtitle = ""
    var symbol = ""
    var checked = "off"
    var enabled = true
    var key = ""
}

func readRows(_ path: String) -> [MenuRow] {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("can't read the menu rows file \(path)") }
    var rows: [MenuRow] = []
    for (i, raw) in text.components(separatedBy: "\n").enumerated() {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.isEmpty || line.hasPrefix("#") { continue }
        let fields = line.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        func field(_ n: Int, _ empty: String = "") -> String { n < fields.count && !fields[n].isEmpty ? fields[n] : empty }
        let at = "\(path), line \(i + 1)"
        switch field(0) {
        case "sep":
            rows.append(MenuRow(separator: true))
        case "row":
            guard !field(1).isEmpty else { fail("\(at): a row needs a title") }
            let checked = field(4, "off")
            guard ["on", "off", "mixed"].contains(checked) else { fail("\(at): checked must be on, off or mixed, not \"\(checked)\"") }
            let enabled = field(5, "yes")
            guard ["yes", "no"].contains(enabled) else { fail("\(at): enabled must be yes or no, not \"\(enabled)\"") }
            rows.append(MenuRow(separator: false, title: field(1), subtitle: field(2), symbol: field(3),
                                checked: checked, enabled: enabled == "yes", key: field(6)))
        default:
            fail("\(at): the first field must be row or sep, not \"\(field(0))\"")
        }
    }
    guard !rows.isEmpty else { fail("\(path) has no rows") }
    return rows
}

/// The SF Symbols the rows name, by row number. Fails on a name this Mac doesn't know.
func loadSymbols(_ rows: [MenuRow]) -> [Int: NSImage] {
    // The same size the app asks for (rowImage() in AppDelegate+Menu.swift), so the symbols aren't drawn bigger here.
    let config = NSImage.SymbolConfiguration(pointSize: NSFont.menuFont(ofSize: 0).pointSize, weight: .regular, scale: .small)
    var out: [Int: NSImage] = [:]
    for (i, r) in rows.enumerated() where !r.separator && !r.symbol.isEmpty {
        guard let s = NSImage(systemSymbolName: r.symbol, accessibilityDescription: nil)?.withSymbolConfiguration(config) else {
            fail("no SF Symbol named \"\(r.symbol)\" on this Mac (row \"\(r.title)\")")
        }
        out[i] = s
    }
    return out
}

func symbol(_ name: String, size: CGFloat, weight: NSFont.Weight) -> NSImage {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
    guard let s = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) else {
        fail("no SF Symbol named \"\(name)\" on this Mac")
    }
    return s
}

func drawMenu(_ rows: [MenuRow], symbols: [Int: NSImage], dark: Bool, into dir: URL) {
    let theme = appearance(dark: dark)
    let font = NSFont.menuFont(ofSize: 0)
    let small = NSFont.menuFont(ofSize: NSFont.smallSystemFontSize)
    let checkmark = symbol("checkmark", size: 11, weight: .semibold)
    let dash = symbol("minus", size: 11, weight: .semibold)
    // Spacing close to a system menu: 22 pt rows, 5 pt above and below, a state column, then symbol and title.
    let lineH = lineHeight(font), smallH = lineHeight(small)
    let rowH: CGFloat = 22, sepH: CGFloat = 11, padY: CGFloat = 5
    let markX: CGFloat = 8, contentX: CGFloat = 22, symbolBox: CGFloat = 18, symbolGap: CGFloat = 6, rightPad: CGFloat = 20
    func height(_ r: MenuRow) -> CGFloat { r.separator ? sepH : r.subtitle.isEmpty ? rowH : rowH + smallH }
    func textX(_ i: Int) -> CGFloat { symbols[i] == nil ? contentX : contentX + symbolBox + symbolGap }
    let keyW = rows.map { textWidth($0.key, font) }.max() ?? 0
    var panelW: CGFloat = 160
    for (i, r) in rows.enumerated() where !r.separator {
        let w = textX(i) + max(textWidth(r.title, font), textWidth(r.subtitle, small)) + (keyW > 0 ? 24 + keyW : 0) + rightPad
        panelW = max(panelW, ceil(w))
    }
    let panelH = padY * 2 + rows.map(height).reduce(0, +)
    let margin: CGFloat = 32, captionGap: CGFloat = 12
    let canvas = NSSize(width: panelW + margin * 2, height: ceil(margin + panelH + captionGap + smallH + 20))

    writePNG(dark ? "menu-dark.png" : "menu-light.png", in: dir, size: canvas) {
        theme.performAsCurrentDrawingAppearance {
            fill(NSRect(x: 0, y: 0, width: ceil(canvas.width), height: canvas.height),
                 dark ? NSColor(srgbRed: 0.10, green: 0.11, blue: 0.14, alpha: 1) : NSColor(srgbRed: 0.78, green: 0.82, blue: 0.88, alpha: 1))
            let panel = NSRect(x: margin, y: canvas.height - margin - panelH, width: panelW, height: panelH)
            let shape = NSBezierPath(roundedRect: panel, xRadius: 10, yRadius: 10)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.5 : 0.22)
            shadow.shadowBlurRadius = 14
            shadow.shadowOffset = NSSize(width: 0, height: -5)
            shadow.set()
            (dark ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.96, alpha: 1)).setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
            let edge = NSBezierPath(roundedRect: panel.insetBy(dx: 0.25, dy: 0.25), xRadius: 9.75, yRadius: 9.75)
            edge.lineWidth = 0.5
            (dark ? NSColor(white: 1, alpha: 0.18) : NSColor(white: 0, alpha: 0.12)).setStroke()
            edge.stroke()

            var top = panel.maxY - padY
            for (i, r) in rows.enumerated() {
                let h = height(r)
                let row = NSRect(x: panel.minX, y: top - h, width: panel.width, height: h)
                top -= h
                if r.separator {
                    fill(NSRect(x: row.minX + 10, y: row.midY - 0.25, width: row.width - 20, height: 0.5), .separatorColor)
                    continue
                }
                let ink: NSColor = r.enabled ? .labelColor : .tertiaryLabelColor
                let titleY = r.subtitle.isEmpty ? row.minY + (h - lineH) / 2 : row.maxY - 3 - lineH
                if r.checked != "off" {
                    let mark = r.checked == "on" ? checkmark : dash
                    drawTinted(mark, in: fit(mark.size, in: NSRect(x: row.minX + markX, y: row.midY - 6, width: 12, height: 12)), color: ink)
                }
                if let s = symbols[i] {
                    let box = NSRect(x: row.minX + contentX, y: row.midY - symbolBox / 2, width: symbolBox, height: symbolBox)
                    drawTinted(s, in: fit(s.size, in: box), color: ink)
                }
                drawText(r.title, x: row.minX + textX(i), y: titleY, font: font, color: ink)
                if !r.subtitle.isEmpty {
                    drawText(r.subtitle, x: row.minX + textX(i), y: titleY - smallH, font: small,
                             color: r.enabled ? .secondaryLabelColor : .tertiaryLabelColor)
                }
                if !r.key.isEmpty {
                    drawText(r.key, x: row.maxX - rightPad - textWidth(r.key, font), y: titleY, font: font,
                             color: r.enabled ? .secondaryLabelColor : .tertiaryLabelColor)
                }
            }
            drawText("Drawn from the row list, not a screenshot.", x: panel.minX, y: panel.minY - captionGap - smallH,
                     font: small, color: .secondaryLabelColor)
        }
    }
}

// ---- Run ----

// Never show anything: no Dock icon, no menu bar item, and no window is ever put on screen.
NSApplication.shared.setActivationPolicy(.accessory)

let args = CommandLine.arguments
guard args.count == 4 else { fail("usage: wakey-preview <output folder> <menu rows file> <AppIcon.icns> (run it through preview.sh)") }
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
// Check every input before drawing anything.
let rows = readRows(args[2])
let symbols = loadSymbols(rows)
guard let appIcon = NSImage(contentsOfFile: args[3]), appIcon.isValid else { fail("can't read the app icon \(args[3])") }
do {
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
} catch {
    fail("can't make the output folder \(outDir.path): \(error.localizedDescription)")
}

drawFaces(into: outDir)
#if WAKEY_HAS_BLEND
drawFade(into: outDir)
#else
FileHandle.standardError.write(Data("wakey-preview: no fade.png: this version has no blendedFace() (no switch fade)\n".utf8))
#endif
drawAppIcon(appIcon, into: outDir)
drawHelp(dark: false, icon: appIcon, into: outDir)
drawHelp(dark: true, icon: appIcon, into: outDir)
drawMenu(rows, symbols: symbols, dark: false, into: outDir)
drawMenu(rows, symbols: symbols, dark: true, into: outDir)
exit(0)

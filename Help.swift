// Wakey Help: what the two faces mean and what each menu item does. Opened from the menu.
// Uses nothing from the app but awakeIcon and sleepIcon (Icons.swift): the preview tool
// (tools/Preview.swift) builds this file with only Icons.swift.
import AppKit

/// The battery level for "Allow Sleep on Low Battery", in percent. For now a copy of `lowBatteryPercent`
/// (PowerLogic.swift, from the power branch): the lead points it at that constant when the branches meet.
/// If it does, the preview tool must build PowerLogic.swift too.
private let helpLowBatteryPercent = 10

/// The version line, for example "Version 1.3", from the app's Info.plist (build.sh writes it).
/// Empty outside an app bundle.
var versionText: String {
    (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String).map { "Version \($0)" } ?? ""
}

/// The help text. The two menu bar faces sit in front of their own lines.
func helpText() -> NSAttributedString {
    let body = NSFont.systemFont(ofSize: 13)
    let bold = NSFont.systemFont(ofSize: 13, weight: .semibold)
    let out = NSMutableAttributedString()
    // A line that starts with a face wraps under its text, not back under the face.
    let faceIndent = 18 + ("  " as NSString).size(withAttributes: [.font: body]).width
    func style(indent: CGFloat) -> NSParagraphStyle {
        let para = NSMutableParagraphStyle()
        para.paragraphSpacing = 9
        para.lineSpacing = 1.5
        para.headIndent = indent
        return para
    }
    func add(_ title: String, _ text: String, face: NSImage? = nil, last: Bool = false) {
        let start = out.length
        if let face {
            let a = NSTextAttachment()
            a.image = face
            a.bounds = NSRect(x: 0, y: -4, width: 18, height: 18)   // sits on the text line
            out.append(NSAttributedString(attachment: a))
            out.append(NSAttributedString(string: "  ", attributes: [.font: body]))
        }
        out.append(NSAttributedString(string: title + " ", attributes: [.font: bold]))
        out.append(NSAttributedString(string: text + (last ? "" : "\n"), attributes: [.font: body]))
        out.addAttribute(.paragraphStyle, value: style(indent: face == nil ? 0 : faceIndent),
                         range: NSRange(location: start, length: out.length - start))
    }
    add("Orange and smiling:", "staying awake. The Mac keeps running with the lid closed.", face: awakeIcon)
    add("Blue and sleepy:", "normal sleep. The Mac sleeps like any other Mac.", face: sleepIcon)
    add("Click", "the face to switch. Right-click it for the menu.")
    add("Top of the menu:", "shows since when the Mac has been staying awake.")
    add("Lights Off When Lid Closes:", "while orange, closing the lid turns off the screen and the keyboard light. This locks the Mac. With an external display, only the keyboard light goes off.")
    add("Allow Sleep on Low Battery:", "on battery at \(helpLowBatteryPercent)% or less, Wakey switches back to normal sleep by itself, so the Mac can't run flat in a bag. On unless you untick it.")
    add("Open at Login:", "starts Wakey when you log in.")
    add("Quit:", "switches back to normal sleep first, so the Mac is never left stuck awake. A restart keeps the setting you had.")
    add("Password:", "the first switch asks for your password once. After that, never again.", last: true)
    out.addAttribute(.foregroundColor, value: NSColor.labelColor, range: NSRange(location: 0, length: out.length))
    return out
}

/// The Help window: a standard alert with the app icon, the version, and the help text below.
func makeHelpAlert() -> NSAlert {
    let a = NSAlert()
    a.messageText = "Wakey Help"
    a.informativeText = versionText
    let width: CGFloat = 380
    let label = NSTextField(wrappingLabelWithString: "")
    label.attributedStringValue = helpText()
    label.isSelectable = false
    label.preferredMaxLayoutWidth = width
    let fit = label.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: 10_000)) ?? NSSize(width: width, height: 300)
    // The alert puts the accessory view about 4 points left of the title text (measured in an off-screen render);
    // a wider plain container with the label shifted right lines the two left edges up.
    let shift: CGFloat = 4
    label.frame = NSRect(x: shift, y: 0, width: width, height: ceil(fit.height))
    let box = NSView(frame: NSRect(x: 0, y: 0, width: width + shift, height: ceil(fit.height)))
    box.addSubview(label)
    a.accessoryView = box
    a.addButton(withTitle: "OK")
    return a
}

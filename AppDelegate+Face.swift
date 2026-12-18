// The face in the menu bar: which one shows, and how it changes from one to the other.
import AppKit

/// The face on the button and the fade between the two. Extensions can't hold stored properties, so it lives here.
private final class FaceState {
    var awake: Bool?                // the face shown (or being faded to); nil until the first one is shown
    var label = ""                  // what VoiceOver reads
    var timer: Timer?               // only while a fade runs
    var start: TimeInterval = 0     // when the running fade started (system uptime)
}
private let face = FaceState()
private let fadeTime: TimeInterval = 0.2

extension AppDelegate {
    /// Shows the awake (orange) or sleepy (blue) face on the menu bar button. `label` is what VoiceOver reads.
    /// A switch cross-fades over 0.2 s. No fade for the first face or with Reduce Motion on. refreshState()
    /// calls this often with the same face: then it only keeps the label current, with no redraw and no timer.
    func showFace(awake: Bool, label: String) {
        let img = awake ? awakeIcon : sleepIcon
        if img.isTemplate { img.isTemplate = false }
        if img.accessibilityDescription != label { img.accessibilityDescription = label }
        face.label = label
        guard face.awake != awake else { return }   // already showing it, or fading to it
        let first = face.awake == nil
        face.awake = awake
        let now = ProcessInfo.processInfo.systemUptime
        // Switched back in the middle of a fade: turn it around from what is on screen now.
        let left = face.timer == nil ? 0 : max(0, fadeTime - (now - face.start))
        face.timer?.invalidate()
        face.timer = nil
        if first || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            item.button?.image = img
            return
        }
        face.start = now - left
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.fadeStep() }
        RunLoop.main.add(t, forMode: .common)   // .common: keeps going while the menu is open
        face.timer = t
        fadeStep()   // the first frame right away, so VoiceOver has the new label at once
    }

    /// One frame of the fade. At the end the plain face goes back on the button and the timer stops.
    private func fadeStep() {
        guard let awake = face.awake else { return }
        let to = awake ? awakeIcon : sleepIcon
        let p = (ProcessInfo.processInfo.systemUptime - face.start) / fadeTime
        guard p < 1 else {
            face.timer?.invalidate()
            face.timer = nil
            item.button?.image = to
            return
        }
        let eased = max(0, p * p * (3 - 2 * p))   // starts and ends gently
        let frame = blendedFace(from: awake ? sleepIcon : awakeIcon, to: to, fraction: CGFloat(eased))
        frame.accessibilityDescription = face.label
        item.button?.image = frame
    }
}

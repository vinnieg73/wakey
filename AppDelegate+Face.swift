// The face in the menu bar: which one shows, and how it changes from one to the other.
import AppKit

extension AppDelegate {
    /// Shows the awake (orange) or sleepy (blue) face on the menu bar button. `label` is what VoiceOver reads.
    func showFace(awake: Bool, label: String) {
        let img = awake ? awakeIcon : sleepIcon
        img.isTemplate = false
        img.accessibilityDescription = label
        item.button?.image = img
    }
}

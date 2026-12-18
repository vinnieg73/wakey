// Switching sleep: reading the state, the no-password sudo rule, and running pmset.
import Foundation
import IOKit

let pmset = "/usr/bin/pmset"

/// True when lid-closed sleep is currently disabled. Read from IOKit (no process started);
/// `pmset -g` only if IOKit doesn't have the value.
func sleepDisabled() -> Bool {
    sleepDisabledFromIOKit() ?? sleepDisabledFromPmset()
}

/// IOPMrootDomain's SleepDisabled, the value `pmset -g` shows (the same place `lidClosed()` reads the lid).
/// nil when the property isn't there.
func sleepDisabledFromIOKit() -> Bool? {
    let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    guard root != 0 else { return nil }
    defer { IOObjectRelease(root) }
    let v = IORegistryEntryCreateCFProperty(root, "SleepDisabled" as CFString, kCFAllocatorDefault, 0)
    return (v?.takeRetainedValue() as? NSNumber)?.boolValue   // a boolean or a number: both come as NSNumber
}

/// The old way, kept as the fallback: runs `pmset -g` and finds the SleepDisabled line.
func sleepDisabledFromPmset() -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: pmset)
    p.arguments = ["-g"]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice   // nobody reads it: a full pipe would block pmset
    guard (try? p.run()) != nil else { return false }
    let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    for line in out.split(separator: "\n") {
        let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
        if parts.first == "SleepDisabled" { return parts.last == "1" }
    }
    return false
}

// One rule file per user. sudo skips files with a '.' in the name, so anything odd becomes '_'.
let sudoersFile: String = {
    let safe = String(String.UnicodeScalarView(NSUserName().unicodeScalars.map { c -> Unicode.Scalar in
        let ok = (c.value >= 48 && c.value <= 57) || (c.value >= 65 && c.value <= 90) || (c.value >= 97 && c.value <= 122) || c == "-" || c == "_"
        return ok ? c : "_"
    }))
    return "/etc/sudoers.d/sleeptoggle-" + safe
}()

let legacySudoersFile = "/etc/sudoers.d/sleeptoggle"   // older installs: one shared file

/// True when Wakey's rule file (or the legacy one) is in /etc/sudoers.d. Only checks that it exists.
func ruleFileExists() -> Bool {
    FileManager.default.fileExists(atPath: sudoersFile) || FileManager.default.fileExists(atPath: legacySudoersFile)
}

/// Runs pmset through sudo without a password. Returns whether it worked, and what went to stderr.
func sudoPmset(_ on: Bool) -> (ok: Bool, err: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
    p.arguments = ["-n", pmset, "-a", "disablesleep", on ? "1" : "0"]
    let errPipe = Pipe()
    p.standardOutput = FileHandle.nullDevice; p.standardError = errPipe
    guard (try? p.run()) != nil else { return (false, "") }
    let err = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    let ok = p.terminationStatus == 0
    if ok { waitForSleepState(on) }
    return (ok, err)
}

/// After pmset set the value: the system hands it on to IOKit, which could land a moment after pmset exits.
/// Everything that runs right after a switch (the face, Lights Off, the low-battery note) reads IOKit, so
/// wait here until it shows the new value. Normally no wait at all; gives up after half a second.
private func waitForSleepState(_ on: Bool) {
    let end = ProcessInfo.processInfo.systemUptime + 0.5
    // No IOKit value (nil): sleepDisabled() runs pmset -g, which is right at once.
    while let seen = sleepDisabledFromIOKit(), seen != on, ProcessInfo.processInfo.systemUptime < end {
        usleep(10_000)   // 10 ms
    }
}

/// Wraps text in single quotes for /bin/sh.
func shQuote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

/// One-time setup (asks for the password once): lets this user run ONLY
/// `pmset -a disablesleep 0` and `pmset -a disablesleep 1` without a password.
func installRule() -> SwitchResult {
    let rule = "\(NSUserName()) ALL=(root) NOPASSWD: \(pmset) -a disablesleep 0, \(pmset) -a disablesleep 1"
    // The root shell writes the rule itself into a root-owned staging file (the '.' makes sudo ignore it),
    // checks that file, then moves it into place. No user-writable file is involved at any point.
    let staged = shQuote("/etc/sudoers.d/.\((sudoersFile as NSString).lastPathComponent).new")
    let sh = "/bin/rm -f \(staged) && (umask 0337 && printf '%s\\n' \(shQuote(rule)) > \(staged))"
        + " && /usr/sbin/chown root:wheel \(staged) && /bin/chmod 0440 \(staged)"
        + " && /usr/sbin/visudo -cf \(staged) && /bin/mv -f \(staged) \(shQuote(sudoersFile))"
        + " || { /bin/rm -f \(staged); exit 1; }"
    // AppleScript string: escape backslashes and double quotes.
    let asString = sh.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let script = "do shell script \"\(asString)\" with prompt \"Wakey needs your password once. After that, it switches sleep without asking.\" with administrator privileges"
    guard let apple = NSAppleScript(source: script) else { return .failed }   // never "done" without running it
    var err: NSDictionary?
    apple.executeAndReturnError(&err)
    if err == nil { return .done }
    return (err?[NSAppleScript.errorNumber] as? Int) == -128 ? .cancelled : .failed   // -128: user cancelled
}

var askedForPassword = false   // set when the password box was shown

func setSleepDisabled(_ on: Bool) -> SwitchResult {
    askedForPassword = false
    let first = sudoPmset(on)
    if first.ok { return .done }
    // Our rule is there and sudo ran pmset, so pmset failed: asking for the password won't help.
    // (`sudo -n -l` can't tell this: any other NOPASSWD rule makes it pass. See Logic.swift.)
    if !failureNeedsRule(ruleFileExists: ruleFileExists(), sudoStderr: first.err) { return .pmsetFailed }
    askedForPassword = true
    let r = installRule()
    guard r == .done else { return r }
    let again = sudoPmset(on)
    return again.ok ? .done : resultAfterInstall(sudoStderr: again.err)
}

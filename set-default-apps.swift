// Sets the default apps listed in .duti (`<bundle id> <.extension or UTI> <role>`).
//
// duti can't set dynamic types (extensions no installed app declares, error -50), and on
// recent macOS a default-app change only takes effect once you confirm it in a dialog.
// This sets each type that isn't already right through NSWorkspace, one at a time, and
// waits for the dialog. The role column is ignored: NSWorkspace sets every role.
// Usage: swift set-default-apps.swift [.duti]
import AppKit
import UniformTypeIdentifiers

let path = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".duti"
guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
  print("cannot read \(path)"); exit(1)
}

let workspace = NSWorkspace.shared
var changed = 0, skipped: [String] = [], failed: [String] = []

for line in text.split(separator: "\n") {
  let fields = line.split(separator: " ").map(String.init)
  guard fields.count >= 2, !fields[0].hasPrefix("#") else { continue }
  let (bundleID, target) = (fields[0], fields[1])
  let type = target.hasPrefix(".") ? UTType(filenameExtension: String(target.dropFirst())) : UTType(target)
  guard let type else { skipped.append(target); continue }
  guard let app = workspace.urlForApplication(withBundleIdentifier: bundleID) else {
    print("\(bundleID) is not installed"); exit(1)
  }
  if let current = workspace.urlForApplication(toOpen: type), Bundle(url: current)?.bundleIdentifier == bundleID { continue }

  print("\(target): confirm the dialog to open it with \(app.deletingPathExtension().lastPathComponent)")
  var done = false
  workspace.setDefaultApplication(at: app, toOpen: type) { error in
    if let error { failed.append("\(target) (\(error.localizedDescription))") } else { changed += 1 }
    done = true
  }
  while !done { RunLoop.main.run(until: Date().addingTimeInterval(0.2)) }
}

print("changed \(changed)")
if !skipped.isEmpty { print("not a file extension or known type, skipped: \(skipped.joined(separator: " "))") }
if !failed.isEmpty { print("failed: \(failed.joined(separator: ", "))"); exit(1) }

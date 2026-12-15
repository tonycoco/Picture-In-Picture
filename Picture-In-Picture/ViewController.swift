import SafariServices
import SwiftUI

final class ViewController: NSViewController {
  override func loadView() {
    let content = NSHostingView(rootView: ExtensionSetup())
    content.setFrameSize(content.fittingSize)
    view = content
  }

  override func viewWillAppear() {
    super.viewWillAppear()
    view.window?.titleVisibility = .hidden
    view.window?.titlebarAppearsTransparent = true
  }
}

private struct ExtensionSetup: View {
  private enum Status { case checking, enabled, disabled, unavailable }
  private let identifier = (Bundle.main.bundleIdentifier ?? "com.tonycoco.Picture-In-Picture") + ".Extension"
  @State private var status = Status.checking
  @State private var opening = false
  @State private var settingsError = false

  private var settingsName: String {
    if #available(macOS 13, *) { return "Safari Settings" }
    return "Safari Preferences"
  }

  var body: some View {
    VStack(spacing: 0) {
      Image(nsImage: NSApplication.shared.applicationIconImage)
        .resizable()
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)

      Text("Picture in Picture")
        .font(.title.bold())
        .accessibilityAddTraits(.isHeader)
        .padding(.top, 8)

      statusLabel
        .font(.headline)
        .padding(.top, 10)

      Text(instructions)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 320)
        .padding(.top, 8)

      settingsButton
        .controlSize(.large)
        .keyboardShortcut(.defaultAction)
        .disabled(opening)
        .padding(.top, 24)
    }
    .frame(width: 420)
    .padding(.top, 4)
    .padding(.bottom, 32)
    .onAppear(perform: refresh)
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      refresh()
    }
    .alert("Couldn’t Open \(settingsName)", isPresented: $settingsError) {
      Button("OK", role: .cancel) {}
    } message: {
      Text("Open \(settingsName) and select Extensions. If Picture in Picture is missing, check for another copy of the app, then quit and reopen Safari.")
    }
  }

  @ViewBuilder private var statusLabel: some View {
    switch status {
    case .checking:
      Text("Checking Safari…")
    case .enabled:
      Label {
        Text("Extension enabled")
      } icon: {
        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
      }
    case .disabled:
      Label("Extension off", systemImage: "minus.circle")
    case .unavailable:
      Label("Extension unavailable", systemImage: "exclamationmark.triangle")
    }
  }

  private var instructions: String {
    switch status {
    case .enabled:
      return "Play a video in Safari, then click Picture in Picture in the toolbar. Click again to return it to the page."
    case .disabled:
      return "In \(settingsName), select Extensions and turn on Picture in Picture."
    case .checking:
      return "Checking whether Picture in Picture is enabled in Safari."
    case .unavailable:
      return "Safari couldn’t find the extension. Check for another copy of the app, then quit and reopen Safari."
    }
  }

  @ViewBuilder private var settingsButton: some View {
    let button = Button(action: openSettings) {
      Label("Quit and Open \(settingsName)…", systemImage: "safari")
    }
    if #available(macOS 26, *) {
      button.buttonStyle(.glassProminent)
    } else {
      button.buttonStyle(.borderedProminent)
    }
  }

  private func refresh() {
    SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: identifier) { state, _ in
      DispatchQueue.main.async {
        guard let state else {
          status = .unavailable
          return
        }
        status = state.isEnabled ? .enabled : .disabled
      }
    }
  }

  private func openSettings() {
    opening = true
    SFSafariApplication.showPreferencesForExtension(withIdentifier: identifier) { error in
      DispatchQueue.main.async {
        if error == nil {
          NSApplication.shared.terminate(nil)
        } else {
          opening = false
          settingsError = true
        }
      }
    }
  }
}

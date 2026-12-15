import Cocoa
import SafariServices
import WebKit

private let extensionBundleIdentifier = "com.tonycoco.Picture-In-Picture.Extension"

class ViewController: NSViewController, WKNavigationDelegate {
  @IBOutlet var webView: WKWebView!

  override func viewDidLoad() {
    super.viewDidLoad()

    webView.navigationDelegate = self
    webView.configuration.userContentController.add(SettingsHandler(), name: "controller")

    guard let page = Bundle.main.url(forResource: "Main", withExtension: "html"),
          let resources = Bundle.main.resourceURL else {
      webView.loadHTMLString("<p>Unable to load setup instructions. Please reinstall Picture-In-Picture.</p>", baseURL: nil)
      return
    }
    webView.loadFileURL(page, allowingReadAccessTo: resources)
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    guard webView.url?.isFileURL == true else { return }
    SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: extensionBundleIdentifier) {
      state, error in
      DispatchQueue.main.async {
        let enabled = state.map { String($0.isEnabled) } ?? "null"
        if #available(macOS 13, *) {
          webView.evaluateJavaScript("show(\(enabled), true)")
        } else {
          webView.evaluateJavaScript("show(\(enabled), false)")
        }
        if let error {
          NSApplication.shared.presentError(error)
        }
      }
    }
  }
}

// WKUserContentController retains its handler. Keep it independent of the view.
private final class SettingsHandler: NSObject, WKScriptMessageHandler {
  func userContentController(
    _ userContentController: WKUserContentController, didReceive message: WKScriptMessage
  ) {
    guard message.body as? String == "open-preferences" else { return }

    SFSafariApplication.showPreferencesForExtension(withIdentifier: extensionBundleIdentifier) {
      error in
      DispatchQueue.main.async {
        if let error {
          NSApplication.shared.presentError(error)
        } else {
          NSApplication.shared.terminate(nil)
        }
      }
    }
  }
}

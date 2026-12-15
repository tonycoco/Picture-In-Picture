import SafariServices

class SafariExtensionHandler: SFSafariExtensionHandler {
  // Safari can create multiple handlers. Access shared state only on the main queue.
  private static var pagesWithVideos = Set<SFSafariPage>()

  override func messageReceived(
    withName messageName: String,
    from page: SFSafariPage,
    userInfo: [String: Any]?
  ) {
    let available: Bool
    switch messageName {
    case "videosChanged":
      guard let value = userInfo?["available"] as? Bool else { return }
      available = value
    case "pageUnloaded":
      available = false
    default:
      return
    }

    DispatchQueue.main.async {
      let changed = available
        ? Self.pagesWithVideos.insert(page).inserted
        : Self.pagesWithVideos.remove(page) != nil
      if changed {
        SFSafariApplication.setToolbarItemsNeedUpdate()
      }
    }
  }

  override func toolbarItemClicked(in window: SFSafariWindow) {
    getActivePage(in: window) { page in
      page?.dispatchMessageToScript(withName: "toolbarItemClicked")
    }
  }

  override func validateToolbarItem(
    in window: SFSafariWindow, validationHandler: @escaping (Bool, String) -> Void
  ) {
    getActivePage(in: window) { page in
      DispatchQueue.main.async {
        validationHandler(page.map { Self.pagesWithVideos.contains($0) } ?? false, "")
      }
    }
  }

  private func getActivePage(in window: SFSafariWindow, completion: @escaping (SFSafariPage?) -> Void) {
    window.getActiveTab { tab in
      guard let tab else {
        completion(nil)
        return
      }
      tab.getActivePage(completionHandler: completion)
    }
  }
}

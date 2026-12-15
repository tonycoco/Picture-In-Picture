import SafariServices

struct VideoAvailability<Page: Hashable> {
  private var frames: [Page: Set<String>] = [:]

  func hasVideo(on page: Page) -> Bool {
    frames[page] != nil
  }

  // Return true only when the first player appears or the last one disappears.
  mutating func update(page: Page, frameID: String, available: Bool) -> Bool {
    let previous = hasVideo(on: page)
    if available {
      frames[page, default: []].insert(frameID)
    } else {
      frames[page]?.remove(frameID)
      if frames[page]?.isEmpty == true {
        frames.removeValue(forKey: page)
      }
    }
    return previous != hasVideo(on: page)
  }
}

class SafariExtensionHandler: SFSafariExtensionHandler {
  // Safari can create multiple handlers. Access shared state only on the main queue.
  private static var videos = VideoAvailability<SFSafariPage>()

  override func messageReceived(
    withName messageName: String,
    from page: SFSafariPage,
    userInfo: [String: Any]?
  ) {
    guard let frameID = userInfo?["frameID"] as? String else { return }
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
      let changed = Self.videos.update(page: page, frameID: frameID, available: available)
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
        validationHandler(page.map { Self.videos.hasVideo(on: $0) } ?? false, "")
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

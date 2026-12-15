@main
struct VideoAvailabilityTests {
  static func main() {
    var state = VideoAvailability<String>()
    // A YouTube watch page can load empty frames after the player.
    precondition(state.update(page: "watch", frameID: "player", available: true))
    precondition(!state.update(page: "watch", frameID: "empty", available: false))
    precondition(state.hasVideo(on: "watch"))
    precondition(!state.hasVideo(on: "other"))

    // Removing one player must leave the other one usable.
    precondition(!state.update(page: "watch", frameID: "embed", available: true))
    precondition(!state.update(page: "watch", frameID: "player", available: false))
    precondition(state.hasVideo(on: "watch"))
    precondition(state.update(page: "watch", frameID: "embed", available: false))
    precondition(!state.hasVideo(on: "watch"))
    print("Frame availability tests passed")
  }
}

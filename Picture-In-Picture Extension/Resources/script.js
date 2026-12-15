(() => {
  const videos = document.getElementsByTagName("video");
  const pipMode = "picture-in-picture";
  // Safari routes every frame in a tab through the same SFSafariPage.
  const frameID = crypto.getRandomValues(new Uint32Array(4)).join("-");
  let available;
  let pendingUpdate;

  function visibleArea(video) {
    const style = getComputedStyle(video);
    if (style.visibility !== "visible" || style.opacity === "0" || style.display === "none") {
      return 0;
    }

    const { left, right, top, bottom } = video.getBoundingClientRect();
    const width = Math.min(right, window.innerWidth) - Math.max(left, 0);
    const height = Math.min(bottom, window.innerHeight) - Math.max(top, 0);
    return Math.max(0, width) * Math.max(0, height);
  }

  function togglePiP() {
    // Always exit the current player first, even when paused or offscreen.
    for (const video of videos) {
      if (video.webkitPresentationMode === pipMode) {
        video.webkitSetPresentationMode("inline");
        return;
      }
    }

    let best;
    let bestPriority = -1;
    let bestArea = 0;
    for (const video of videos) {
      if (
        typeof video.webkitSetPresentationMode !== "function" ||
        typeof video.webkitSupportsPresentationMode !== "function" ||
        !video.webkitSupportsPresentationMode(pipMode)
      ) continue;

      const playing = !video.paused && !video.ended;
      const audible = playing && !video.muted && video.volume > 0;
      const priority = audible ? 2 : playing ? 1 : 0;
      if (priority < bestPriority) continue;

      const area = visibleArea(video);
      if (!area && !audible) continue;
      if (priority > bestPriority || area > bestArea) {
        best = video;
        bestPriority = priority;
        bestArea = area;
      }
    }
    best?.webkitSetPresentationMode(pipMode);
  }

  function syncAvailability() {
    pendingUpdate = undefined;
    const next = videos.length > 0;
    if (next === available) return;
    available = next;
    safari.extension.dispatchMessage("videosChanged", { frameID, available });
  }

  // Batch DOM churn without waiting for a paint in background tabs.
  const observer = new MutationObserver(() => {
    if (pendingUpdate === undefined) {
      pendingUpdate = setTimeout(syncAvailability, 50);
    }
  });

  function start() {
    observer.observe(document, { childList: true, subtree: true });
    syncAvailability();
  }

  safari.self.addEventListener("message", (event) => {
    if (event.name === "toolbarItemClicked") togglePiP();
  });

  window.addEventListener("pagehide", () => {
    observer.disconnect();
    clearTimeout(pendingUpdate);
    pendingUpdate = undefined;
    available = undefined;
    safari.extension.dispatchMessage("pageUnloaded", { frameID });
  });
  window.addEventListener("pageshow", (event) => {
    if (event.persisted) start();
  });
  start();
})();

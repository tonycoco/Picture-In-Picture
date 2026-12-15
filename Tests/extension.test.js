const test = require("node:test");
const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const vm = require("node:vm");

const script = readFileSync(
  require.resolve("../Picture-In-Picture Extension/Resources/script.js"), "utf8"
);

function video(options = {}) {
  return {
    paused: false,
    muted: false,
    volume: 1,
    webkitPresentationMode: "inline",
    webkitSupportsPresentationMode: mode => mode === "picture-in-picture",
    webkitSetPresentationMode(mode) { this.webkitPresentationMode = mode; },
    getBoundingClientRect: () => ({ left: 0, top: 0, right: 100, bottom: 100 }),
    ...options,
  };
}

function page(videos) {
  const events = {};
  const messages = [];
  const frameIDs = [];
  const timers = new Set();
  let lookups = 0;
  vm.runInNewContext(script, {
    crypto: require("node:crypto").webcrypto,
    window: {
      innerWidth: 800, innerHeight: 600,
      addEventListener(name, callback) { events[name] = callback; },
    },
    document: {
      getElementsByTagName(name) {
        assert.equal(name, "video");
        lookups++;
        return videos;
      },
    },
    safari: {
      self: { addEventListener(name, callback) { events[name] = callback; } },
      extension: {
        dispatchMessage(name, data) {
          frameIDs.push(data.frameID);
          messages.push([name, data.available]);
        },
      },
    },
    MutationObserver: class {
      constructor(callback) { this.callback = callback; }
      observe() { events.mutate = this.callback; }
      disconnect() { delete events.mutate; }
    },
    setTimeout(callback) {
      const timer = { callback };
      timers.add(timer);
      return timer;
    },
    clearTimeout(timer) { timers.delete(timer); },
    getComputedStyle: () => ({ visibility: "visible", opacity: "1" }),
  });
  return {
    events, messages, timers, frameIDs,
    lookups: () => lookups,
    click() { events.message({ name: "toolbarItemClicked" }); },
    flush() {
      for (const timer of timers) timer.callback();
      timers.clear();
    },
  };
}

test("batches mutations and only reports availability changes", () => {
  const videos = [];
  const p = page(videos);
  for (let i = 0; i < 1000; i++) p.events.mutate();
  assert.equal(p.timers.size, 1);
  p.flush();
  const replacement = video();
  for (const next of [[video()], [replacement], [replacement, video()], []]) {
    videos.splice(0, videos.length, ...next);
    p.events.mutate();
    p.flush();
    if (next[0] === replacement && next.length === 1) p.click();
  }
  assert.equal(replacement.webkitPresentationMode, "picture-in-picture");
  assert.equal(p.lookups(), 1);
  assert.deepEqual(p.messages, [
    ["videosChanged", false], ["videosChanged", true], ["videosChanged", false],
  ]);
});

test("pagehide cancels pending work and cache restoration resends availability", () => {
  const videos = [video()];
  const p = page(videos);
  p.events.pageshow({ persisted: false });
  p.events.mutate();
  p.events.pagehide();
  assert.equal(p.timers.size, 0);
  assert.equal(p.events.mutate, undefined);
  p.events.pageshow({ persisted: true });
  videos.pop();
  p.events.mutate();
  p.flush();
  assert.deepEqual(p.messages, [
    ["videosChanged", true], ["pageUnloaded", undefined],
    ["videosChanged", true], ["videosChanged", false],
  ]);
});

test("exits paused PiP before selecting a playing video", () => {
  const playing = video();
  const pip = video({ paused: true, webkitPresentationMode: "picture-in-picture" });
  page([playing, pip]).click();
  assert.equal(pip.webkitPresentationMode, "inline");
  assert.equal(playing.webkitPresentationMode, "inline");
});

test("skips unsupported players and prefers unmuted playback", () => {
  const selected = video();
  page([video({ webkitSupportsPresentationMode: undefined }),
    video({ webkitSupportsPresentationMode: () => false }),
    video({ webkitSetPresentationMode: undefined }),
    video({ muted: true }), selected]).click();
  assert.equal(selected.webkitPresentationMode, "picture-in-picture");
});

test("ranks visible playback ahead of paused video and clips area to viewport", () => {
  const large = video({ paused: true,
    getBoundingClientRect: () => ({ left: 0, top: 0, right: 800, bottom: 600 }) });
  const clipped = video({ muted: true,
    getBoundingClientRect: () => ({ left: 799, top: 0, right: 1600, bottom: 600 }) });
  const selected = video({ muted: true });
  const p = page([clipped, large, selected]);
  p.click();
  assert.equal(selected.webkitPresentationMode, "picture-in-picture");
  p.click();
  clipped.paused = selected.paused = true;
  p.click();
  assert.equal(large.webkitPresentationMode, "picture-in-picture");
});

test("ignores unrelated messages, empty pages and offscreen paused players", () => {
  const videos = [];
  const p = page(videos);
  p.click();
  const hidden = video({ paused: true,
    getBoundingClientRect: () => ({ left: 0, top: 700, right: 800, bottom: 900 }) });
  videos.push(hidden);
  p.click();
  assert.equal(hidden.webkitPresentationMode, "inline");
  const playing = video();
  videos.push(playing);
  p.events.message({ name: "other" });
  assert.equal(playing.webkitPresentationMode, "inline");
});

test("each frame reports its own identity through unload and restore", () => {
  const player = page([video()]);
  const empty = page([]);
  player.events.pagehide();
  player.events.pageshow({ persisted: true });
  const [id] = player.frameIDs;
  assert.ok(id);
  assert.notEqual(id, empty.frameIDs[0]);
  assert.deepEqual(player.frameIDs, [id, id, id]);
});

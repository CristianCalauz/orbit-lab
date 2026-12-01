import { spawn } from "node:child_process";
import { once } from "node:events";
import { mkdtemp, readFile, mkdir } from "node:fs/promises";
import { createServer } from "node:http";
import { cpus, platform } from "node:os";
import { join, resolve } from "node:path";
import { setTimeout as delay } from "node:timers/promises";

const [browserPath, directory = "dist", preset = "large-belt", profile = "desktop", throttle = "1"] = process.argv.slice(2);
const rate = Number(throttle);
if (!browserPath || !["desktop", "mobile"].includes(profile) || !Number.isFinite(rate) || rate < 1) {
  throw new Error("Usage: node tools/benchmark.mjs path-to-chromium [directory] [preset] [desktop|mobile] [cpu-throttle-rate]");
}
const viewport = profile === "mobile" ? "390x844" : "1440x960";

const assets = new Map([
  ["/", ["index.html", "text/html"]],
  ["/styles.css", ["styles.css", "text/css"]],
  ["/orbit.js", ["orbit.js", "application/javascript"]],
  ["/orbit-worker.js", ["orbit-worker.js", "application/javascript"]],
]);
const server = createServer(async (req, res) => {
  const asset = assets.get(new URL(req.url, "http://127.0.0.1").pathname);
  try {
    if (!asset) throw new Error("Unknown asset");
    const body = await readFile(resolve(directory, asset[0]));
    res.writeHead(200, { "Content-Type": asset[1], "Cache-Control": "no-store" });
    res.end(body);
  } catch {
    res.writeHead(404).end();
  }
});

await mkdir(".qa", { recursive: true });
const browserProfile = await mkdtemp(resolve(".qa/bench-"));
server.listen(0, "127.0.0.1");
await once(server, "listening");
const origin = "http://127.0.0.1:" + server.address().port;
const browser = spawn(browserPath, [
  "--headless=new", "--disable-gpu", "--disable-background-networking", "--no-first-run",
  "--remote-debugging-port=0", "--window-size=1440,960", "--user-data-dir=" + browserProfile,
  origin,
], { windowsHide: true, stdio: "ignore" });

async function retry(read, timeout = 15_000) {
  const deadline = Date.now() + timeout;
  for (;;) {
    try { return await read(); }
    catch (error) {
      if (Date.now() >= deadline) throw error;
      await delay(80);
    }
  }
}

let socket;
try {
  const port = await retry(async () => (await readFile(join(browserProfile, "DevToolsActivePort"), "utf8")).split("\n")[0]);
  const target = await retry(async () => {
    const targets = await (await fetch("http://127.0.0.1:" + port + "/json/list")).json();
    const page = targets.find((entry) => entry.type === "page" && entry.url.startsWith(origin));
    if (!page) throw new Error("Benchmark page unavailable");
    return page;
  });
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((ready, failure) => {
    socket.addEventListener("open", ready, { once: true });
    socket.addEventListener("error", failure, { once: true });
  });
  let nextId = 0;
  function call(method, params = {}) {
    const id = ++nextId;
    return new Promise((accept, reject) => {
      const timeout = setTimeout(() => {
        socket.removeEventListener("message", receive);
        reject(new Error(method + " timed out"));
      }, 90_000);
      function receive(message) {
        const response = JSON.parse(message.data);
        if (response.id !== id) return;
        clearTimeout(timeout);
        socket.removeEventListener("message", receive);
        if (response.error) reject(new Error(response.error.message));
        else accept(response.result);
      }
      socket.addEventListener("message", receive);
      socket.send(JSON.stringify({ id, method, params }));
    });
  }
  async function evaluate(expression) {
    const result = await call("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
    if (result.exceptionDetails) throw new Error(result.exceptionDetails.exception?.description ?? result.exceptionDetails.text);
    return result.result.value;
  }
  await retry(async () => {
    if (!await evaluate('document.getElementById("body-list")?.children.length > 0')) throw new Error("App did not load");
  });
  if (profile === "mobile") {
    await call("Emulation.setDeviceMetricsOverride", { width: 390, height: 844, deviceScaleFactor: 1, mobile: true });
  }
  if (rate > 1) await call("Emulation.setCPUThrottlingRate", { rate });
  const result = await evaluate(`(async () => {
    const id = (key) => document.getElementById(key);
    const scenario = id("scenario");
    scenario.value = ${JSON.stringify(preset)};
    if (!scenario.value) throw new Error("Unknown preset");
    scenario.dispatchEvent(new Event("change", { bubbles: true }));
    const count = parseInt(id("body-count").textContent, 10);
    const raf = () => new Promise(requestAnimationFrame);
    const deadline = performance.now() + 60_000;
    async function waitFor(condition) {
      while (!condition()) {
        if (performance.now() > deadline) throw new Error("Simulation did not become ready");
        await raf();
      }
    }
    const playhead = id("playhead");
    const starts = performance.now();
    id("play").click();
    const clickMs = performance.now() - starts;
    await waitFor(() => Number(playhead.value) > 0);
    const firstFrameMs = performance.now() - starts;
    await waitFor(() => !id("run-progress") || id("run-progress").hidden);
    const replayReadyMs = performance.now() - starts;
    const intervals = [];
    let stamp = await raf();
    const t0 = stamp;
    const frameStart = Number(playhead.value);
    await new Promise((done) => {
      function visit(next) {
        intervals.push(next - stamp);
        stamp = next;
        if (next - t0 < 3000) requestAnimationFrame(visit);
        else done();
      }
      requestAnimationFrame(visit);
    });
    intervals.sort((a, b) => a - b);
    const summary = performance.getEntriesByName("orbit:solver-complete").at(-1)?.detail;
    return {
      browser: navigator.userAgent, preset: scenario.value, bodies: count,
      startClickMs: clickMs, firstPlaybackFrameMs: firstFrameMs, replayReadyMs,
      playbackFrameP95Ms: intervals[Math.ceil(intervals.length * .95) - 1],
      framesPerSecond: (Number(playhead.value) - frameStart) / ((stamp - t0) / 1000),
      solverMs: summary?.solverMs ?? null, solverPath: summary?.path ?? "main-thread",
      simulatedDaysPerSecond: summary?.simulatedDaysPerSecond ?? null,
      replayBytes: summary?.replayBytes ?? null,
    };
  })()`);
  console.log(JSON.stringify({ cpu: cpus()[0]?.model, platform: platform(), profile, viewport, cpuThrottleRate: rate, ...result }, null, 2));
} finally {
  socket?.close();
  browser.kill();
  server.close();
}

"use strict";
const http = require("http");
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const puppeteer = require("puppeteer-core");

const ROOT = path.resolve(__dirname, "../..");
const PLAYER_DIR = path.join(ROOT, "OriginalPlayer");
const CHROME = process.env.CHROME_PATH || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".wasm": "application/wasm",
  ".swf": "application/x-shockwave-flash",
  ".nes": "application/octet-stream",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".svg": "image/svg+xml"
};

function startServer(rootDir) {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const urlPath = decodeURIComponent((req.url || "/").split("?")[0]);
      const safePath = path.normalize(urlPath).replace(/^(\.\.(\/|\\|$))+/, "");
      let filePath = path.join(rootDir, safePath === "/" ? "index.html" : safePath);
      if (!filePath.startsWith(rootDir) || !fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
        res.writeHead(404);
        res.end("Not found");
        return;
      }
      const ext = path.extname(filePath).toLowerCase();
      res.writeHead(200, {
        "Content-Type": MIME[ext] || "application/octet-stream",
        "Cache-Control": "no-store"
      });
      fs.createReadStream(filePath).pipe(res);
    });
    server.listen(0, "127.0.0.1", () => {
      const addr = server.address();
      resolve({ server, port: addr.port });
    });
  });
}

async function analyzeCanvas(page) {
  // A composited WebGL surface may discard its drawing buffer between frames.
  const gl = await page.evaluate(() => window.tankHost?.game === "tank-2010" && window.tankHost.ready);
  const screen = gl ? await page.screenshot({encoding: "base64"}) : null;
  return page.evaluate(async screenshot => {
    const host = window.tankHost;
    if (!host) return { ok: false, reason: "no window.tankHost" };
    if (host.error) return { ok: false, reason: "host.error: " + host.error };
    if (!host.ready) return { ok: false, reason: "not ready" };
    const canvas = typeof host.getCanvas === "function" ? host.getCanvas() : null;
    if (!canvas || !canvas.width || !canvas.height) return { ok: false, reason: "no canvas" };
    const sample = document.createElement("canvas");
    sample.width = 64;
    sample.height = 48;
    const ctx = sample.getContext("2d");
    let source = canvas;
    if (screenshot) {
      const img = new Image();
      img.src = "data:image/png;base64," + screenshot;
      await img.decode();
      source = img;
    }
    ctx.drawImage(source, 0, 0, sample.width, sample.height);
    const data = ctx.getImageData(0, 0, sample.width, sample.height).data;
    const colors = new Set();
    let nonBlack = 0;
    let sumLuma = 0;
    for (let i = 0; i < data.length; i += 4) {
      const r = data[i], g = data[i + 1], b = data[i + 2];
      const q = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
      colors.add(q);
      const luma = 0.299 * r + 0.587 * g + 0.114 * b;
      sumLuma += luma;
      if (luma > 12) nonBlack++;
    }
    const total = sample.width * sample.height;
    const meta = typeof host.getMeta === "function" ? host.getMeta() : {};
    const debug = typeof host.getDebugState === "function" ? host.getDebugState() : null;
    const minColors = host.runtime === "nes" ? 2 : 4;
    const minRatio = host.runtime === "nes" ? 0.015 : 0.04;
    return {
      ok: colors.size >= minColors && nonBlack > total * minRatio,
      uniqueColors: colors.size,
      nonBlackRatio: +(nonBlack / total).toFixed(3),
      meanLuma: +(sumLuma / total).toFixed(1),
      canvasWidth: canvas.width,
      canvasHeight: canvas.height,
      runtime: host.runtime,
      source: host.source,
      meta,
      debug
    };
  }, screen);
}

async function verifySharedControls(page, game) {
  if (game.id === "battle-city-1985") {
    const read = () => page.evaluate(() => {
      const controls = window.tankHost.nes.controllers;
      return [controls[1].state[4], controls[1].state[0], controls[2].state[4], controls[2].state[0]].map(n=>n&1);
    });
    const keys = ["KeyW","KeyJ","Space","ArrowUp","ShiftRight"];
    for (const key of keys) await page.keyboard.down(key);
    if ((await read()).join("") !== "1111") throw Error("two-player keyboard chord");
    await page.evaluate(() => window.tankInput.setController(0,16));
    for (const key of ["KeyW","KeyJ","Space","ShiftRight"]) await page.keyboard.up(key);
    if ((await read()).join("") !== "0110") throw Error("keyboard/controller ownership");
    await page.evaluate(() => window.tankInput.setController(0,0));
    await page.keyboard.up("ArrowUp");
    if ((await read()).join("") !== "0000") throw Error("stuck NES input");
  }
  if (game.id === "tank-trouble" || game.id === "ballistics-big-battle-tanks") {
    const ok = await page.evaluate(maze => {
      const h=window.tankHost, input=window.tankInput, log=[];
      const record=e=>log.push([e.type,e.code].join("/"));
      for (const event of ["keydown","keyup"]) h.player.addEventListener(event,record,true);
      const canvas=h.getCanvas();
      for (const event of ["pointerdown","pointerup"]) canvas.addEventListener(event,record,true);
      input.setController(0,maze ? 20 : 16); input.setController(1,maze ? 20 : 16);
      if (maze) { input.setController(2,18); input.setController(2,0); }
      input.setController(0,0);
      const sharedHeld=maze || !log.includes("keyup/Space");
      input.setController(1,0);
      for (const event of ["keydown","keyup"]) h.player.removeEventListener(event,record,true);
      for (const event of ["pointerdown","pointerup"]) canvas.removeEventListener(event,record,true);
      const keys=maze?["KeyE","KeyQ","ArrowUp","KeyM"]:["Space"];
      return sharedHeld && keys.every(k=>["keydown","keyup"].every(t=>log.filter(x=>x===t+"/"+k).length===1))
          && (!maze || ["pointerdown/","pointerup/"].every(k=>log.includes(k)));
    }, game.id === "tank-trouble");
    if (!ok) throw Error("shared Flash controls");
  }
}

async function verifyOne(browser, port, game, mode, opts) {
  const page = await browser.newPage();
  await page.setViewport({ width: 600, height: 450, deviceScaleFactor: 2 });
  const errors = [];
  const externalRequests = [];

  await page.setRequestInterception(true);
  page.on("request", (req) => {
    const u = req.url();
    if (u.startsWith(`http://127.0.0.1:${port}/`) || u.startsWith("data:") || u.startsWith("blob:")) {
      req.continue();
    } else {
      externalRequests.push(u);
      req.abort();
    }
  });
  page.on("pageerror", (e) => errors.push("pageerror: " + e.message));
  page.on("console", (msg) => {
    if (msg.type() === "error" || /%cERROR%c/.test(msg.text())) errors.push("console.error: " + msg.text());
  });
  await page.evaluateOnNewDocument(() => {
    window.tankSilent = true;
    window.tankStartMuted = true;
  });

  const url = `http://127.0.0.1:${port}/index.html?game=${encodeURIComponent(game.id)}&mode=${encodeURIComponent(mode)}`;
  let result = { id: game.id, runtime: game.runtime, mode, pass: false, errors, externalRequests };
  try {
    await page.goto(url, { waitUntil: "domcontentloaded", timeout: 25000 });
    const deadline = Date.now() + 20000;
    let probe = null;
    while (Date.now() < deadline) {
      probe = await analyzeCanvas(page);
      if (probe.ok) break;
      await new Promise((r) => setTimeout(r, 350));
    }
    if (!probe || !probe.ok) {
      result.reason = probe ? probe.reason || `low visual entropy (colors=${probe.uniqueColors}, nonBlack=${probe.nonBlackRatio})` : "timeout";
      result.probe = probe;
      return result;
    }

    // Exercise every native option on one live player and read the VM/RAM state.
    const live = await page.evaluate(() => {
      const h = window.tankHost, core = h.nes || h.player, canvas = h.getCanvas(), url = location.href;
      const originalMode = h.mode;
      const checks = [];
      h.setGod(false);
      for (const {id} of h.entry.liveOptions) {
        const on = h.setCheat(id, true) && h.getCheatState().enabled.includes(id);
        const off = h.setCheat(id, false) && !h.getCheatState().enabled.includes(id);
        checks.push([id, Boolean(on && off)]);
      }
      h.setGod(originalMode === "god");
      return { checks, sameSession: h === window.tankHost && core === (h.nes || h.player) &&
          canvas === h.getCanvas() && url === location.href };
    });
    result.live = live;
    if (!live.sameSession || !live.checks.every(check => check[1])) {
      result.reason = "live VM round trip failed"; return result;
    }

    await verifySharedControls(page,game);

    // Let animations settle a bit then capture cover
    await new Promise((r) => setTimeout(r, 900));
    if (opts.capture && mode === "original") {
      const editionDir = path.join(PLAYER_DIR, "editions", game.id);
      fs.mkdirSync(editionDir, { recursive: true });
      await page.screenshot({ path: path.join(editionDir, "cover.png") });
    }

    // Send start / play inputs to test responsiveness and capture gameplay frame
    if (game.runtime === "nes") {
      // Advance actual emulated frames, even when a headless tab receives few animation callbacks.
      const advance = n => page.evaluate(count => window.tankHost.stepFrames(count), n);
      await advance(110);
      for (let press = 0; press < 4; press++) {
        await page.keyboard.down("Enter");
        await advance(2);
        await page.keyboard.up("Enter");
        await advance(72);
      }
      await page.keyboard.down("KeyW");
      await page.keyboard.down("Space");
      await advance(100);
      await page.keyboard.up("Space");
      await page.keyboard.up("KeyW");
    } else {
      // Click center/lower-center common Play button regions + press Enter/Space
      await page.mouse.click(300, 260);
      await new Promise((r) => setTimeout(r, 400));
      await page.mouse.click(300, 320);
      await new Promise((r) => setTimeout(r, 400));
      await page.keyboard.press("Enter");
      await new Promise((r) => setTimeout(r, 600));
      await page.keyboard.down("ArrowRight");
      await page.keyboard.press("Space");
      await new Promise((r) => setTimeout(r, 350));
      await page.keyboard.up("ArrowRight");
    }

    let postProbe = await analyzeCanvas(page);
    for (let i=0; !postProbe.ok && i<12; i++) {
      await new Promise(resolve => setTimeout(resolve, 250));
      postProbe = await analyzeCanvas(page);
    }
    if (opts.capture && mode === "original") {
      const editionDir = path.join(PLAYER_DIR, "editions", game.id);
      await page.screenshot({ path: path.join(editionDir, "gameplay.png") });
    }

    result.probe = postProbe;
    result.pass = postProbe.ok && errors.length === 0 && externalRequests.length === 0;
    if (!result.pass && !result.reason) {
      if (errors.length > 0) result.reason = errors.join("; ");
      else if (externalRequests.length > 0) result.reason = "external requests: " + externalRequests.join(", ");
      else result.reason = "post-input probe failed";
    }
  } catch (err) {
    result.reason = String(err);
  } finally {
    await page.close();
  }
  return result;
}

async function main() {
  const args = process.argv.slice(2);
  const filterGame = args.includes("--game") ? args[args.indexOf("--game") + 1] : null;
  const capture = args.includes("--capture");
  const outIdx = args.indexOf("--out");
  const outPath = outIdx >= 0 ? args[outIdx + 1] : null;

  const catalog = JSON.parse(fs.readFileSync(path.join(PLAYER_DIR, "catalog.json"), "utf8"));
  const games = filterGame ? catalog.games.filter((g) => g.id === filterGame) : catalog.games;
  if (!games.length) {
    console.error("No matching games in catalog.json");
    process.exit(1);
  }

  const { server, port } = await startServer(PLAYER_DIR);
  const browser = await puppeteer.launch({
    executablePath: CHROME,
    headless: "new",
    args: ["--mute-audio", "--no-sandbox", "--disable-gpu-sandbox", "--autoplay-policy=no-user-gesture-required"]
  });

  const results = [];
  try {
    for (const game of games) {
      for (const mode of ["original", "god"]) {
        const res = await verifyOne(browser, port, game, mode, { capture });
        results.push(res);
        console.log(`[${res.pass ? "PASS" : "FAIL"}] ${game.id} (${game.runtime}/${mode}) colors=${res.probe?.uniqueColors ?? 0} nonBlack=${res.probe?.nonBlackRatio ?? 0}${res.reason ? " reason=" + res.reason : ""}`);
      }
    }
  } finally {
    await browser.close();
    server.close();
  }

  const summary = {
    verifiedAt: new Date().toISOString(),
    totalChecks: results.length,
    passed: results.filter((r) => r.pass).length,
    failed: results.filter((r) => !r.pass).length,
    results
  };
  if (outPath) {
    fs.writeFileSync(outPath, JSON.stringify(summary, null, 2) + "\n");
  }
  if (summary.failed > 0) process.exit(1);
}

module.exports = {startServer, CHROME};
if (require.main === module) main().catch((err) => {
  console.error(err);
  process.exit(1);
});

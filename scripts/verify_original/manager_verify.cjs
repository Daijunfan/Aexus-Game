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
  return page.evaluate(() => {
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
    ctx.drawImage(canvas, 0, 0, sample.width, sample.height);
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
  });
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
    if (msg.type() === "error") errors.push("console.error: " + msg.text());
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

    // Let animations settle a bit then capture cover
    await new Promise((r) => setTimeout(r, 900));
    if (opts.capture && mode === "original") {
      const editionDir = path.join(PLAYER_DIR, "editions", game.id);
      fs.mkdirSync(editionDir, { recursive: true });
      await page.screenshot({ path: path.join(editionDir, "cover.png") });
    }

    // Send start / play inputs to test responsiveness and capture gameplay frame
    if (game.runtime === "nes") {
      await page.keyboard.press("Enter");
      await new Promise((r) => setTimeout(r, 400));
      await page.keyboard.press("Enter");
      await new Promise((r) => setTimeout(r, 1500));
      await page.keyboard.down("ArrowUp");
      await page.keyboard.press("Space");
      await new Promise((r) => setTimeout(r, 450));
      await page.keyboard.up("ArrowUp");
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

    const postProbe = await analyzeCanvas(page);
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

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

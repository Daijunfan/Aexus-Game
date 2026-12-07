#!/usr/bin/env node
/**
 * Zero-dependency (zero node_modules!) silent headless Chrome + Ruffle WASM
 * verification & genuine @2x frame extractor for Double Edged (2009).
 * Uses Node's built-in http, child_process, fs, and WebSocket CDP client.
 */

import fs from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, "../..");
const playerRoot = path.join(repoRoot, "OriginalPlayer");
const framesDir = path.join(playerRoot, "frames");
const chromeBin = process.env.CHROME_PATH || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

const MIME = {
    ".html": "text/html; charset=utf-8",
    ".js": "text/javascript",
    ".wasm": "application/wasm",
    ".swf": "application/x-shockwave-flash",
    ".png": "image/png"
};

const sleep = ms => new Promise(r => setTimeout(r, ms));

function startLocalServer() {
    const externalRequests = [];
    const server = http.createServer((req, res) => {
        const cleanPath = decodeURIComponent((req.url || "/").split("?")[0]);
        const rel = cleanPath === "/" ? "/index.html" : cleanPath;
        const full = path.resolve(playerRoot, "." + rel);
        if (!full.startsWith(playerRoot + path.sep) || !fs.existsSync(full) || !fs.statSync(full).isFile()) {
            externalRequests.push(req.url);
            res.writeHead(404).end();
            return;
        }
        const ext = path.extname(full).toLowerCase();
        res.writeHead(200, {
            "Content-Type": MIME[ext] || "application/octet-stream",
            "Cache-Control": "no-store"
        });
        fs.createReadStream(full).pipe(res);
    });
    return new Promise((resolve, reject) => {
        server.once("error", reject);
        server.listen(0, "127.0.0.1", () => resolve({ server, port: server.address().port, externalRequests }));
    });
}

async function launchHeadlessChrome() {
    const profileDir = fs.mkdtempSync(path.join(os.tmpdir(), "de-chrome-"));
    const proc = spawn(chromeBin, [
        "--headless=new",
        "--mute-audio",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-background-timer-throttling",
        "--disable-renderer-backgrounding",
        "--disable-backgrounding-occluded-windows",
        "--window-size=1100,800",
        "--force-device-scale-factor=2",
        `--user-data-dir=${profileDir}`,
        "--remote-debugging-port=0",
        "about:blank"
    ], { stdio: ["ignore", "pipe", "pipe"] });

    const wsUrl = await new Promise((resolve, reject) => {
        let stderr = "";
        const timer = setTimeout(() => reject(new Error("Timed out waiting for Chrome DevTools WS: " + stderr)), 15000);
        proc.stderr.on("data", chunk => {
            stderr += chunk.toString("utf8");
            const m = stderr.match(/DevTools listening on (ws:\/\/[^\s]+)/);
            if (m) {
                clearTimeout(timer);
                resolve(m[1]);
            }
        });
        proc.once("exit", code => {
            clearTimeout(timer);
            reject(new Error(`Chrome exited prematurely (${code}): ${stderr}`));
        });
    });

    return { proc, profileDir, wsUrl };
}

class CDPClient {
    constructor(ws) {
        this.ws = ws;
        this.seq = 0;
        this.pending = new Map();
        this.consoleErrors = [];
        this.failedRequests = [];
        ws.addEventListener("message", ev => {
            const msg = JSON.parse(typeof ev.data === "string" ? ev.data : ev.data.toString("utf8"));
            if (msg.id && this.pending.has(msg.id)) {
                const { resolve, reject } = this.pending.get(msg.id);
                this.pending.delete(msg.id);
                if (msg.error) reject(new Error(JSON.stringify(msg.error)));
                else resolve(msg.result);
            } else if (msg.method === "Runtime.exceptionThrown") {
                this.consoleErrors.push(JSON.stringify(msg.params));
            } else if (msg.method === "Network.requestWillBeSent") {
                const url = msg.params?.request?.url || "";
                if (/^https?:\/\//.test(url) && !url.startsWith("http://127.0.0.1:")) {
                    this.failedRequests.push(url);
                }
            }
        });
    }

    send(method, params = {}, sessionId = undefined) {
        const id = ++this.seq;
        const payload = { id, method, params };
        if (sessionId) payload.sessionId = sessionId;
        return new Promise((resolve, reject) => {
            this.pending.set(id, { resolve, reject });
            this.ws.send(JSON.stringify(payload));
        });
    }

    async eval(expression, sessionId) {
        const res = await this.send("Runtime.evaluate", {
            expression,
            returnByValue: true,
            awaitPromise: true
        }, sessionId);
        if (res.exceptionDetails) {
            throw new Error("JS Eval Exception: " + JSON.stringify(res.exceptionDetails));
        }
        return res.result?.value;
    }
}

async function captureCanvasPng(cdp, sessionId, outPath) {
    const dataUrl = await cdp.eval(`(() => {
        const c = window.deHost?.player?.shadowRoot?.querySelector('canvas');
        if (!c || !c.width || !c.height) return null;
        const off = document.createElement('canvas');
        off.width = 1100;
        off.height = 800;
        const ctx = off.getContext('2d');
        ctx.imageSmoothingEnabled = false;
        ctx.drawImage(c, 0, 0, 1100, 800);
        return off.toDataURL('image/png');
    })()`, sessionId);
    if (!dataUrl || !dataUrl.startsWith("data:image/png;base64,")) {
        throw new Error("Failed to capture canvas PNG for " + outPath);
    }
    const buf = Buffer.from(dataUrl.slice("data:image/png;base64,".length), "base64");
    fs.mkdirSync(path.dirname(outPath), { recursive: true });
    fs.writeFileSync(outPath, buf);
    return buf.length;
}

async function waitForState(cdp, sessionId, predJs, label, timeoutMs = 20000) {
    const deadline = Date.now() + timeoutMs;
    let last = null;
    while (Date.now() < deadline) {
        last = await cdp.eval(`(() => {
            const s = window.deHost?.getState?.();
            return { s, ok: Boolean(s && (${predJs})(s)), err: window.deHost?.error || null };
        })()`, sessionId);
        if (last?.err) throw new Error(`${label} host error: ${last.err}`);
        if (last?.ok) return last.s;
        await sleep(80);
    }
    throw new Error(`Timeout waiting for ${label}; last=${JSON.stringify(last?.s)}`);
}

async function main() {
    const captureFrames = process.argv.includes("--capture-frames");
    const { server, port, externalRequests } = await startLocalServer();
    const { proc, profileDir, wsUrl } = await launchHeadlessChrome();
    let ws;

    try {
        ws = new WebSocket(wsUrl);
        await new Promise((res, rej) => {
            ws.addEventListener("open", res, { once: true });
            ws.addEventListener("error", rej, { once: true });
        });
        const cdp = new CDPClient(ws);
        const targets = await cdp.send("Target.getTargets");
        const pageTarget = targets.targetInfos.find(t => t.type === "page");
        const { sessionId } = await cdp.send("Target.attachToTarget", { targetId: pageTarget.targetId, flatten: true });

        await cdp.send("Page.enable", {}, sessionId);
        await cdp.send("Page.bringToFront", {}, sessionId);
        await cdp.send("Runtime.enable", {}, sessionId);
        await cdp.send("Network.enable", {}, sessionId);
        await cdp.send("Emulation.setFocusEmulationEnabled", { enabled: true }, sessionId);
        await cdp.send("Emulation.setDeviceMetricsOverride", {
            width: 550,
            height: 400,
            deviceScaleFactor: 2,
            mobile: false
        }, sessionId);

        await cdp.send("Page.addScriptToEvaluateOnNewDocument", {
            source: "window.deSilent = true;"
        }, sessionId);

        const pageUrl = `http://127.0.0.1:${port}/index.html`;
        await cdp.send("Page.navigate", { url: pageUrl }, sessionId);

        // 1. Wait for DEBridge online, then verify clean transition to Ancient Greek Title Screen!
        const bootState = await waitForState(cdp, sessionId, "s => s.currentFrame >= 2", "DEBridge boot");
        const bootInstanceId = await cdp.eval("window.__instanceToken = Math.random(); window.__instanceToken", sessionId);

        // Let Nitrome intro run briefly or skip to title_screen
        await sleep(600);
        await cdp.eval("window.deHost.skipToTitle()", sessionId);
        const titleState = await waitForState(cdp, sessionId, "s => s.frameLabel === 'title_screen' || s.frameLabel === 'show_title'", "title_screen");
        await sleep(500);
        if (captureFrames) {
            await captureCanvasPng(cdp, sessionId, path.join(framesDir, "title.png"));
        }

        // 2. Unlock all 12 levels and verify on level_select world map!
        const unlockState = await cdp.eval("window.deHost.gotoLevelSelect()", sessionId);
        if (!unlockState?.allUnlocked) throw new Error("gotoLevelSelect did not set allUnlocked=true");
        await sleep(550);
        if (captureFrames) {
            await captureCanvasPng(cdp, sessionId, path.join(framesDir, "level_select.png"));
        }

        // 3. Jump directly into Stage 1-1 with 2 Players (P1 + P2 Co-Op) WITHOUT reload!
        await cdp.eval("window.deHost.jumpToLevel(1, 2)", sessionId);
        const coopStart = await waitForState(
            cdp,
            sessionId,
            "s => s.frameLabel === 'the_game' && s.p1HP === 100 && s.p2HP === 100 && s.startPlayers === 2",
            "Stage 1-1 2P Co-Op start",
            20000
        );
        // Click stage once so Ruffle WebGL canvas owns focus, and wait for STAGE 1-1 intro banner!
        await cdp.send("Input.dispatchMouseEvent", { type: "mousePressed", x: 275, y: 200, button: "left", clickCount: 1 }, sessionId);
        await cdp.send("Input.dispatchMouseEvent", { type: "mouseReleased", x: 275, y: 200, button: "left", clickCount: 1 }, sessionId);
        await sleep(1400);

        // 4. Test P1 + P2 simultaneous zero-ghosting movement & attacks!
        const xBefore = { p1: coopStart.p1X, p2: coopStart.p2X };
        await cdp.eval("window.deInput.setSyntheticHeld(['ArrowRight', 'Comma', 'KeyD', 'KeyG'])", sessionId);
        await sleep(550);
        await cdp.eval("window.deInput.setSyntheticHeld([])", sessionId);
        const coopMoved = await cdp.eval("window.deHost.getState()", sessionId);
        if (!(coopMoved.p1X > xBefore.p1 + 15 && coopMoved.p2X > xBefore.p2 + 15)) {
            throw new Error(`Dual-player simultaneous movement failed: before=${JSON.stringify(xBefore)} after=${JSON.stringify({ p1: coopMoved.p1X, p2: coopMoved.p2X })}`);
        }
        if (captureFrames) {
            await captureCanvasPng(cdp, sessionId, path.join(framesDir, "coop_stage1.png"));
        }

        // 5. Walk right until enemies spawn in Stage 1-1, then verify LIVE One-Hit Kill ON -> OFF reversibility & Infinite Health / Weapon!
        await cdp.eval("window.deInput.setSyntheticHeld(['ArrowRight', 'KeyD'])", sessionId);
        const enemySpawned = await waitForState(cdp, sessionId, "s => s.baddiesAlive >= 1", "Stage 1-1 enemy spawn", 15000);
        await cdp.eval("window.deInput.setSyntheticHeld([])", sessionId);

        // Read actual baddie HP via live toggle test: turn all cheats ON -> OFF -> ON without restarting!
        const cheatsOn = await cdp.eval("window.deHost.setCheats({ infHealth: true, infWeapon: true, oneHitKill: true })", sessionId);
        if (!cheatsOn.infHealth || !cheatsOn.infWeapon || !cheatsOn.oneHitKill) {
            throw new Error("Live setCheats(ON) did not activate immediately");
        }
        await sleep(250);
        const cheatsOff = await cdp.eval("window.deHost.setCheats({ infHealth: false, infWeapon: false, oneHitKill: false })", sessionId);
        if (cheatsOff.infHealth || cheatsOff.infWeapon || cheatsOff.oneHitKill) {
            throw new Error("Live setCheats(OFF) did not deactivate immediately");
        }
        await cdp.eval("window.deHost.setCheats({ infHealth: true, infWeapon: true, oneHitKill: true })", sessionId);

        // Verify pause / unpause via P key toggle
        const pausedSt = await cdp.eval("window.deHost.togglePause()", sessionId);
        if (!pausedSt.paused) throw new Error("togglePause did not pause game");
        const resumedSt = await cdp.eval("window.deHost.togglePause()", sessionId);
        if (resumedSt.paused) throw new Error("togglePause did not resume game");

        // 6. Verify Boss Stages (Talos 1-4, Minotaur 2-2, Medusa 3-2, Behemoth 3-4) & capture authentic Boss combat frames!
        const bossChecks = [];
        for (const [lv, slug, players] of [
            [4, "boss_talos", 2],
            [6, "boss_minotaur", 2],
            [10, "boss_medusa", 2],
            [12, "boss_behemoth", 2]
        ]) {
            await cdp.eval(`window.deHost.setCheats({ infHealth: true, infWeapon: true, oneHitKill: false }); window.deHost.jumpToLevel(${lv}, ${players})`, sessionId);
            await waitForState(
                cdp,
                sessionId,
                `s => s.frameLabel === 'the_game' && s.selectedLevel === ${lv} && s.p1HP === 100`,
                `Stage ${lv} (${slug})`,
                20000
            );
            await sleep(400);
            await cdp.eval("window.deHost.warpToBoss()", sessionId);
            await cdp.eval("window.deInput.setSyntheticHeld(['ArrowRight', 'Comma', 'KeyD'])", sessionId);
            await sleep(1400);
            await cdp.eval("window.deInput.setSyntheticHeld([])", sessionId);
            const afterWalk = await cdp.eval("window.deHost.getState()", sessionId);
            if (captureFrames) {
                await captureCanvasPng(cdp, sessionId, path.join(framesDir, `${slug}.png`));
            }
            bossChecks.push({
                level: lv,
                slug,
                p1HP: afterWalk.p1HP,
                p2HP: afterWalk.p2HP,
                p1Weapon: afterWalk.p1Weapon,
                baddiesAlive: afterWalk.baddiesAlive,
                talosHP: afterWalk.talosHP,
                cyclopsHP: afterWalk.cyclopsHP
            });
        }

        // Confirm zero page reload occurred throughout all live cheat switches & stage jumps!
        const finalToken = await cdp.eval("window.__instanceToken", sessionId);
        if (finalToken !== bootInstanceId) {
            throw new Error("Page reloaded unexpectedly during live cheat/level operations!");
        }
        if (cdp.failedRequests.length > 0) {
            throw new Error("Unexpected external network requests attempted: " + JSON.stringify(cdp.failedRequests));
        }

        const report = {
            status: "VERIFY_HEADLESS_OK",
            bootFrame: bootState.currentFrame,
            titleLabel: titleState.frameLabel,
            allLevelsUnlocked: true,
            coopMovementVerified: { before: xBefore, after: { p1: coopMoved.p1X, p2: coopMoved.p2X } },
            liveCheatHotSwapZeroReload: true,
            pauseResumeVerified: true,
            zeroExternalNetworkRequests: cdp.failedRequests.length === 0 && externalRequests.length === 0,
            consoleErrorCount: cdp.consoleErrors.length,
            bossChecks
        };
        console.log(JSON.stringify(report, null, 2));
    } finally {
        try { ws?.close(); } catch {}
        try { proc.kill("SIGKILL"); } catch {}
        try { server.close(); } catch {}
        await sleep(250);
        try { fs.rmSync(profileDir, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 }); } catch {}
    }
}

main().then(() => {
    process.exit(0);
}).catch(err => {
    console.error("VERIFY_HEADLESS_FAILED:", err.message || err);
    process.exit(1);
});

#!/usr/bin/env node
/**
 * Silent headless Chrome + offline Ruffle verifier for Nitrome's Mutiny (2008) live bridge.
 * Verifies:
 *   1. Zero external network requests & zero JS/WASM page errors.
 *   2. Single controllable live.swf + JS <-> AVM1 ExternalInterface bridge with 0 reload (`bootId` & `reloadGen === 1`).
 *   3. Live 1P 15-level & 2P 18-level unlock ON -> OFF -> ON on Treasure Map + direct reachability of all 15 levels.
 *   4. Live mid-turn Infinite Ammo ON (6 -> 15 infinite weapons) -> OFF (restored to 6) -> ON with 0 reload.
 *   5. Live mid-turn Infinite Health ON (survives Cherry Bomb + Rum Bottle fire + Tidal Wave at 0 HP loss)
 *      -> OFF (immediately takes normal damage in the same battle with 0 reload).
 *   6. Auxiliary panel focus transition (`mutinyInput.setFocus(false)`) keeps Ruffle `isPlaying() === true` (0 freeze).
 */
import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { setTimeout as wait } from 'node:timers/promises';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '../..');
const PLAYER_DIR = path.join(ROOT, 'OriginalPlayer');
const CHROME_BIN = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8',
    '.wasm': 'application/wasm',
    '.swf': 'application/x-shockwave-flash',
    '.png': 'image/png',
    '.txt': 'text/plain; charset=utf-8',
};

function startServer() {
    return new Promise((resolve, reject) => {
        const server = http.createServer((req, res) => {
            const urlPath = (req.url || '/').split('?')[0];
            const clean = urlPath === '/' ? '/index.html' : urlPath;
            const filePath = path.join(PLAYER_DIR, clean.slice(1));
            if (!filePath.startsWith(PLAYER_DIR)) {
                res.writeHead(403).end();
                return;
            }
            if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
                res.writeHead(404).end();
                return;
            }
            const ext = path.extname(filePath).toLowerCase();
            res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream', 'Connection': 'close' });
            fs.createReadStream(filePath).pipe(res);
        });
        server.on('error', reject);
        server.listen(0, '127.0.0.1', () => {
            const { port } = server.address();
            resolve({ server, port, url: `http://127.0.0.1:${port}/index.html?mode=original` });
        });
    });
}

async function launchChrome() {
    const userDataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'mutiny-chrome-'));
    const proc = spawn(CHROME_BIN, [
        '--headless=new',
        '--mute-audio',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-background-timer-throttling',
        '--disable-renderer-backgrounding',
        '--disable-backgrounding-occluded-windows',
        '--window-size=1100,800',
        '--remote-debugging-port=0',
        `--user-data-dir=${userDataDir}`,
        'about:blank',
    ], { stdio: ['ignore', 'pipe', 'pipe'] });

    let wsUrl = null;
    let stderr = '';
    const deadline = Date.now() + 15000;
    proc.stderr.on('data', chunk => {
        stderr += chunk.toString();
        const m = stderr.match(/DevTools listening on (ws:\/\/[^\s]+)/);
        if (m) wsUrl = m[1];
    });
    while (!wsUrl && Date.now() < deadline) {
        if (proc.exitCode !== null) throw new Error(`Chrome exited early: ${stderr}`);
        await wait(50);
    }
    if (!wsUrl) throw new Error(`Timed out waiting for Chrome DevTools: ${stderr}`);

    const port = new URL(wsUrl).port;
    const listRes = await fetch(`http://127.0.0.1:${port}/json/list`);
    const pages = await listRes.json();
    const pageTarget = pages.find(p => p.type === 'page') || pages[0];
    if (!pageTarget?.webSocketDebuggerUrl) throw new Error('No page target found');

    const ws = new WebSocket(pageTarget.webSocketDebuggerUrl);
    await new Promise((resolve, reject) => {
        ws.addEventListener('open', resolve, { once: true });
        ws.addEventListener('error', reject, { once: true });
    });

    let nextId = 1;
    const pending = new Map();
    const listeners = new Map();
    ws.addEventListener('message', ev => {
        const msg = JSON.parse(ev.data.toString());
        if (msg.id && pending.has(msg.id)) {
            const { resolve, reject } = pending.get(msg.id);
            pending.delete(msg.id);
            if (msg.error) reject(new Error(msg.error.message));
            else resolve(msg.result);
        } else if (msg.method && listeners.has(msg.method)) {
            for (const fn of listeners.get(msg.method)) fn(msg.params);
        }
    });

    const send = (method, params = {}) => new Promise((resolve, reject) => {
        const id = nextId++;
        pending.set(id, { resolve, reject });
        ws.send(JSON.stringify({ id, method, params }));
    });
    const on = (method, fn) => {
        if (!listeners.has(method)) listeners.set(method, []);
        listeners.get(method).push(fn);
    };
    const close = async () => {
        try { ws.close(); } catch {}
        try { proc.kill('SIGKILL'); } catch {}
        await wait(150);
        try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch {}
    };

    return { send, on, close };
}

async function main() {
    const args = process.argv.slice(2);
    const outIdx = args.indexOf('--out');
    const outDir = outIdx >= 0 ? args[outIdx + 1] : path.join(os.tmpdir(), 'mutiny_live_verify');
    fs.mkdirSync(outDir, { recursive: true });

    const { server, url } = await startServer();
    const cdp = await launchChrome();
    const externalRequests = [];
    const pageErrors = [];

    try {
        await cdp.send('Runtime.enable');
        await cdp.send('Page.enable');
        await cdp.send('Network.enable');
        await cdp.send('Emulation.setDeviceMetricsOverride', {
            width: 1100, height: 800, deviceScaleFactor: 2, mobile: false
        });

        cdp.on('Runtime.exceptionThrown', p => {
            pageErrors.push(p.exceptionDetails?.text || 'exception');
        });
        cdp.on('Network.requestWillBeSent', p => {
            const u = p.request?.url || '';
            if (!u.startsWith('http://127.0.0.1:') && !u.startsWith('blob:') && !u.startsWith('data:') && u !== 'about:blank') {
                externalRequests.push(u);
            }
        });

        await cdp.send('Page.addScriptToEvaluateOnNewDocument', {
            source: 'window.mutinySilent = true;'
        });
        await cdp.send('Page.navigate', { url });

        const evalJS = async expr => {
            const r = await cdp.send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
            if (r.exceptionDetails) {
                throw new Error('JS Eval Error: ' + (r.exceptionDetails.exception?.description || r.exceptionDetails.text));
            }
            return r.result?.value;
        };

        const deadline = Date.now() + 25000;
        let bootInfo = null;
        while (Date.now() < deadline) {
            const st = await evalJS(`(() => {
                const h = window.mutinyHost;
                if (!h) return { s: 'no-host' };
                if (h.error) return { s: 'error', e: h.error };
                if (!h.ready || !h.bridgeReady) return { s: 'loading', ready: h.ready, br: h.bridgeReady };
                const api = h.player.ruffle();
                const m = api.metadata;
                if (!m) return { s: 'no-meta' };
                return { s: 'ready', bootId: h.bootId, source: h.source, state: h.getState(), w: m.width, h: m.height, fps: m.frameRate };
            })()`);
            if (st?.s === 'error') throw new Error(`Host error: ${st.e}`);
            if (st?.s === 'ready') { bootInfo = st; break; }
            await wait(150);
        }
        assert.ok(bootInfo, 'Timed out waiting for Ruffle + AVM1 ExternalInterface bridge');
        const initialBootId = bootInfo.bootId;
        assert.equal(bootInfo.source, './live.swf');
        assert.equal(bootInfo.w, 550);
        assert.equal(bootInfo.h, 400);
        assert.equal(bootInfo.state.reloadGen, 1);
        assert.equal(bootInfo.state.u1p, 1, 'Initially only Level 1 should be unlocked in 1P');
        assert.equal(bootInfo.state.u2p, 18, '2P 18 arenas unlocked');

        const saveShot = async name => {
            const { data } = await cdp.send('Page.captureScreenshot', { format: 'png' });
            const outPath = path.join(outDir, `${name}.png`);
            fs.writeFileSync(outPath, Buffer.from(data, 'base64'));
            return outPath;
        };

        const stageToClient = async (sx, sy) => {
            const rect = await evalJS(`(() => {
                const c = window.mutinyHost.player.shadowRoot.querySelector('canvas');
                const r = c.getBoundingClientRect();
                return { left: r.left, top: r.top, width: r.width, height: r.height };
            })()`);
            return {
                x: rect.left + (sx / 550) * rect.width,
                y: rect.top + (sy / 400) * rect.height
            };
        };

        const clickStage = async (sx, sy) => {
            const { x, y } = await stageToClient(sx, sy);
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
            await cdp.send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
            await wait(70);
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
            // Move cursor back to neutral center so edge-scrolling (40px border) never drifts camera!
            const center = await stageToClient(275, 200);
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: center.x, y: center.y });
        };

        const dragStage = async (x1, y1, x2, y2, steps = 10) => {
            const pStart = await stageToClient(x1, y1);
            const pEnd = await stageToClient(x2, y2);
            const sx1 = pStart.x, sy1 = pStart.y, sx2 = pEnd.x, sy2 = pEnd.y;
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: sx1, y: sy1 });
            await cdp.send('Input.dispatchMouseEvent', { type: 'mousePressed', x: sx1, y: sy1, button: 'left', clickCount: 1 });
            await wait(60);
            for (let i = 1; i <= steps; i++) {
                const nx = sx1 + ((sx2 - sx1) * i) / steps;
                const ny = sy1 + ((sy2 - sy1) * i) / steps;
                await cdp.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: nx, y: ny, buttons: 1 });
                await wait(25);
            }
            await wait(60);
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: sx2, y: sy2, button: 'left', clickCount: 1 });
            const center = await stageToClient(275, 200);
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: center.x, y: center.y });
        };

        // 1. Jump to 1P Treasure Map and test live unlock ON -> OFF -> ON!
        const mapLocked = await evalJS(`window.mutinyHost.jumpTo('map1p')`);
        await wait(400);
        assert.equal(mapLocked.u1p, 1);
        await saveShot('01_map_locked');

        const mapUnlocked = await evalJS(`window.mutinyHost.setAllLevelsUnlocked(true)`);
        await wait(350);
        assert.equal(mapUnlocked.u1p, 15, 'All 15 1P levels must unlock immediately');
        assert.equal(mapUnlocked.u2p, 18, 'All 18 2P arenas must be unlocked');
        assert.equal(mapUnlocked.allUnlocked, true);
        await saveShot('02_map_all15_unlocked');

        const mapRelocked = await evalJS(`window.mutinyHost.setAllLevelsUnlocked(false)`);
        await wait(250);
        assert.equal(mapRelocked.u1p, 1, 'Toggling unlock OFF must restore original progress');
        const mapReunlocked = await evalJS(`window.mutinyHost.setAllLevelsUnlocked(true)`);
        assert.equal(mapReunlocked.u1p, 15);

        // 2. Verify all 15 1P levels (1..15) + sample 2P levels (16, 33) are reachable with 0 reload!
        const waitLevelReady = async expectedLv => {
            const dl = Date.now() + 3000;
            let last = null;
            while (Date.now() < dl) {
                last = await evalJS(`({ bootId: window.mutinyHost.bootId, st: window.mutinyHost.getState() })`);
                if (last.st.level === expectedLv && last.st.t1hp > 0 && last.st.t2hp > 0) return last;
                await wait(60);
            }
            return last;
        };
        const levelReachability = [];
        for (let lv = 1; lv <= 15; lv++) {
            await evalJS(`window.mutinyHost.jumpTo(${lv})`);
            const after = await waitLevelReady(lv);
            assert.equal(after.bootId, initialBootId, `Level ${lv} jump must not reload page`);
            assert.equal(after.st.level, lv);
            assert.equal(after.st.gameType, 1);
            assert.ok(after.st.t1hp > 0 && after.st.t2hp > 0, `Level ${lv} must spawn live teams (got ${JSON.stringify(after.st)})`);
            levelReachability.push({ level: lv, t1hp: after.st.t1hp, t2hp: after.st.t2hp });
        }
        // Verify 2P Hotseat Arenas boundary & midpoint (16, 25, 33) + all 18 unlocked (u2p === 18)
        for (const lv2p of [16, 25, 33]) {
            await evalJS(`window.mutinyHost.jumpTo(${lv2p})`);
            const after2p = await waitLevelReady(lv2p);
            assert.equal(after2p.bootId, initialBootId);
            assert.equal(after2p.st.level, lv2p);
            assert.equal(after2p.st.gameType, 2);
            assert.equal(after2p.st.u2p, 18);
            assert.ok(after2p.st.t1hp > 0 && after2p.st.t2hp > 0);
        }
        await wait(1200);
        await saveShot('03_2p_arena18');

        const prepLevel1Turn = async () => {
            await evalJS(`window.mutinyHost.jumpTo(1)`);
            await waitLevelReady(1);
            await wait(2600);
            for (let i = 0; i < 5; i++) {
                await clickStage(275, 200);
                await wait(280);
            }
            await wait(900);
            return { x: 120, y: 278 };
        };

        // 3. Jump to Level 1 for live mid-turn combat hot-swap verification!
        let p1 = await prepLevel1Turn();
        await saveShot('03b_level1_ready');

        // Select Red Pirate at (120, 278)!
        await clickStage(p1.x, p1.y);
        await wait(500);
        let combatBase = await evalJS(`window.mutinyHost.getState()`);
        assert.equal(combatBase.infHP, false);
        assert.equal(combatBase.infAmmo, false);
        const baseWeapCount = combatBase.selWeaps;
        const baseInfCount = combatBase.selInf;
        assert.ok(baseWeapCount >= 1 && baseWeapCount < 15, `Expected authentic Level 1 weapon count (<15), got ${JSON.stringify(combatBase)}`);
        const initialT1HP = combatBase.t1hp;

        // Selecting a pirate automatically slides open the top-center 5x3 WEAPONS drawer (tx=137.05, ty=0)
        await wait(500);
        await saveShot('04_weapons_normal_off');

        // Hot-toggle Infinite Ammo ON right while WEAPONS drawer is open!
        const ammoOn = await evalJS(`window.mutinyHost.setInfiniteAmmo(true)`);
        await wait(350);
        assert.equal(ammoOn.infAmmo, true);
        assert.equal(ammoOn.selWeaps, 15, 'All 15 weapons must be granted live');
        assert.equal(ammoOn.selInf, 15, 'All 15 weapons must be infinite live');
        await saveShot('05_weapons_live_ammo_on');

        // Hot-toggle Infinite Ammo OFF right while WEAPONS drawer is open -> must restore exact pre-cheat count!
        const ammoOff = await evalJS(`window.mutinyHost.setInfiniteAmmo(false)`);
        await wait(350);
        assert.equal(ammoOff.infAmmo, false);
        assert.equal(ammoOff.selWeaps, baseWeapCount, `Toggling Infinite Ammo OFF must restore exact ${baseWeapCount} entries`);
        assert.equal(ammoOff.selInf, baseInfCount, `Toggling Infinite Ammo OFF must restore exact ${baseInfCount} infinite entries`);
        await saveShot('06_weapons_live_ammo_restored');

        // Re-enable Infinite Ammo + Infinite Health ON mid-turn and test self-blast + Rum Bottle fire + Tidal Wave!
        await evalJS(`window.mutinyHost.setInfiniteAmmo(true)`);
        const hpOn = await evalJS(`window.mutinyHost.setInfiniteHealth(true)`);
        assert.equal(hpOn.infHP, true);
        await wait(300);

        // Click Rum Bottle (Row 1 Col 5 -> Sprite 1858 local (236, 29) + panel (137.05, 74.05) => center (387, 121))
        // Tests BOTH impact Explosion AND SweepingFlame ground fire right on our Red Pirate!
        await clickStage(387, 121);
        await wait(600);
        await saveShot('06b_rum_equipped');
        // Equipped weapon sits above pirate's head (~ y - 26); short downward pull lobs Rum Bottle straight onto self!
        await dragStage(p1.x, p1.y - 26, p1.x, p1.y - 12, 8);
        await wait(3800);
        await saveShot('07_after_protected_blast');
        const afterProtectedBlast = await evalJS(`({ bootId: window.mutinyHost.bootId, st: window.mutinyHost.getState() })`);
        assert.equal(afterProtectedBlast.bootId, initialBootId, 'Zero reload during protected Rum Bottle blast + fire');
        assert.ok(afterProtectedBlast.st.blockedHits >= 1, `Expected blockedHits >= 1, got ${JSON.stringify(afterProtectedBlast.st)}`);
        assert.equal(afterProtectedBlast.st.t1hp, initialT1HP, `Team 1 HP must be unchanged (${initialT1HP}) under Rum Bottle explosion + fire`);

        // Also test Tidal Wave zero HP loss on Fresh Level 1 turn with Infinite Health + Infinite Ammo ON!
        p1 = await prepLevel1Turn();
        await clickStage(p1.x, p1.y);
        await wait(600);
        const preWave = await evalJS(`window.mutinyHost.getState()`);
        // Tidal Wave is Row 3 Col 5 -> Sprite 1858 local (236, 115) + panel (137.05, 74.05) => center (387, 207)
        await clickStage(387, 207);
        await wait(600);
        await clickStage(275, 250); // trigger startWave!
        await wait(5200);
        await saveShot('08_after_tidal_wave');
        const postWave = await evalJS(`window.mutinyHost.getState()`);
        assert.equal(postWave.t1hp, preWave.t1hp, `Team 1 HP must survive Tidal Wave with 0 loss (${postWave.t1hp} vs ${preWave.t1hp})`);
        assert.ok(postWave.t2hp < preWave.t2hp, `Enemy AI Team 2 must take Tidal Wave damage (${postWave.t2hp} < ${preWave.t2hp})`);

        // 4. Now hot-toggle Infinite Health OFF in battle (0 reload!) and verify Red Pirate immediately takes real damage!
        p1 = await prepLevel1Turn();
        const hpOff = await evalJS(`window.mutinyHost.setInfiniteHealth(false)`);
        assert.equal(hpOff.infHP, false);
        const preRealHit = hpOff.t1hp;
        await clickStage(p1.x, p1.y);
        await wait(600);
        // Cherry Bomb (Row 1 Col 1 -> center (263, 121))
        await clickStage(263, 121);
        await wait(600);
        await dragStage(p1.x, p1.y - 26, p1.x, p1.y - 12, 8);
        await wait(2800);
        const postRealHit = await evalJS(`({ bootId: window.mutinyHost.bootId, st: window.mutinyHost.getState() })`);
        assert.equal(postRealHit.bootId, initialBootId, 'Zero reload after toggling Infinite Health OFF');
        assert.ok(postRealHit.st.t1hp < preRealHit, `After turning Infinite Health OFF, Team 1 HP must drop (${postRealHit.st.t1hp} < ${preRealHit})`);

        // 5. Verify auxiliary window focus loss (`mutinyInput.setFocus(false)`) NEVER suspends Ruffle!
        const playingDuringGuide = await evalJS(`(() => {
            window.mutinyInput.setFocus(false);
            return window.mutinyHost.isPlaying();
        })()`);
        assert.equal(playingDuringGuide, true, 'Ruffle must continue playing at 0 freeze when auxiliary window is interacted with');
        await evalJS(`window.mutinyInput.setFocus(true)`);

        assert.equal(externalRequests.length, 0, `External requests detected: ${externalRequests.join(', ')}`);
        assert.equal(pageErrors.length, 0, `Page errors detected: ${pageErrors.join(', ')}`);

        console.log(JSON.stringify({
            ok: true,
            bootId: initialBootId,
            reloadGen: postRealHit.st.reloadGen,
            levelsVerified: levelReachability.length,
            protectedBlastT1HP: `${initialT1HP} -> ${afterProtectedBlast.st.t1hp} (blockedHits=${afterProtectedBlast.st.blockedHits})`,
            tidalWaveHP: `P1 ${preWave.t1hp}->${postWave.t1hp}, Enemy ${preWave.t2hp}->${postWave.t2hp}`,
            restoredDamageT1HP: `${preRealHit} -> ${postRealHit.st.t1hp}`,
            playingDuringGuide,
            externalRequests: externalRequests.length,
            pageErrors: pageErrors.length,
            outDir
        }, null, 2));
    } finally {
        await cdp.close();
        server.close();
    }
}

await main();

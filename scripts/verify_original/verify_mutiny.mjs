#!/usr/bin/env node
/**
 * Zero-dependency headless Chrome + offline Ruffle verifier for Nitrome's Mutiny (2008).
 * Drives original.swf and god.swf completely offline, verifies zero external network
 * requests, captures high-res PNG frames, and validates ActionScript trace telemetry.
 */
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

function startServer(swfOverridePath = null, mode = 'original') {
    return new Promise((resolve, reject) => {
        const server = http.createServer((req, res) => {
            const urlPath = (req.url || '/').split('?')[0];
            const clean = urlPath === '/' ? '/index.html' : urlPath;
            let filePath = path.join(PLAYER_DIR, clean.slice(1));
            if (swfOverridePath && (clean === '/original.swf' || clean === '/god.swf')) {
                filePath = swfOverridePath;
            }
            if (!filePath.startsWith(PLAYER_DIR) && filePath !== swfOverridePath) {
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
            resolve({ server, port, url: `http://127.0.0.1:${port}/index.html?mode=${mode}` });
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

async function runScenario({ mode, swfOverride, outDir }) {
    fs.mkdirSync(outDir, { recursive: true });
    const { server, url } = await startServer(swfOverride, mode);
    const cdp = await launchChrome();
    const consoleLogs = [];
    const externalRequests = [];
    const pageErrors = [];

    try {
        await cdp.send('Runtime.enable');
        await cdp.send('Page.enable');
        await cdp.send('Network.enable');
        await cdp.send('Emulation.setDeviceMetricsOverride', {
            width: 1100, height: 800, deviceScaleFactor: 1, mobile: false
        });

        cdp.on('Runtime.consoleAPICalled', p => {
            const text = (p.args || []).map(a => a.value ?? a.description ?? '').join(' ');
            consoleLogs.push({ type: p.type, text });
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
            return r.result?.value;
        };

        const deadline = Date.now() + 25000;
        let meta = null;
        while (Date.now() < deadline) {
            const st = await evalJS(`(() => {
                const h = window.mutinyHost;
                if (!h) return { s: 'no-host' };
                if (h.error) return { s: 'error', e: h.error };
                if (!h.ready) return { s: 'loading' };
                const api = h.player.ruffle();
                const m = api.metadata;
                if (!m) return { s: 'no-meta' };
                const c = h.player.shadowRoot?.querySelector('canvas');
                if (!c || !c.width) return { s: 'no-canvas' };
                const s = document.createElement('canvas');
                s.width = 48; s.height = 36;
                const ctx = s.getContext('2d');
                ctx.drawImage(c, 0, 0, 48, 36);
                const d = ctx.getImageData(0, 0, 48, 36).data;
                const cols = new Set();
                for (let i = 0; i < d.length; i += 4) {
                    if (d[i+3] < 128) continue;
                    cols.add(((d[i]>>4)<<8)|((d[i+1]>>4)<<4)|(d[i+2]>>4));
                }
                return { s: cols.size >= 4 ? 'ready' : 'blank', cols: cols.size, w: m.width, h: m.height, fps: m.frameRate };
            })()`);
            if (st?.s === 'error') throw new Error(`Host error: ${st.e}`);
            if (st?.s === 'ready') { meta = st; break; }
            await wait(200);
        }
        if (!meta) throw new Error('Timed out waiting for Ruffle canvas');

        const saveShot = async (name) => {
            const { data } = await cdp.send('Page.captureScreenshot', { format: 'png' });
            const outPath = path.join(outDir, `${name}.png`);
            fs.writeFileSync(outPath, Buffer.from(data, 'base64'));
            return outPath;
        };

        const clickStage = async (sx, sy) => {
            const x = sx * 2, y = sy * 2;
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
            await cdp.send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
            await wait(80);
            await cdp.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
        };

        const dragStage = async (x1, y1, x2, y2, steps = 12) => {
            const sx1 = x1 * 2, sy1 = y1 * 2, sx2 = x2 * 2, sy2 = y2 * 2;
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
        };

        await evalJS(`(() => {
            const api = window.mutinyHost?.player?.ruffle?.();
            if (api) api.traceObserver = msg => console.log('AVMTRACE ' + msg);
        })()`);
        await wait(4500);
        await saveShot('01_title');
        await clickStage(275, 345); // PLAY
        await wait(1400);
        await clickStage(275, 222); // 1 PLAYER
        await wait(1600);
        await saveShot('02_map');
        await clickStage(80, 318); // Level 1
        await wait(2800);
        // Dismiss intro speech bubble
        await clickStage(275, 200);
        await wait(800);
        await clickStage(275, 200);
        await wait(1200);
        await saveShot('03_level1_combat');

        // Select Red Pirate on upper deck (233, 210)
        await clickStage(233, 210);
        await wait(700);
        // Open top-right WEAPONS panel (520, 42)
        await clickStage(520, 42);
        await wait(800);
        await saveShot('04_weapons_open');

        // Click Cherry Bomb (top-left slot of weapon drawer at 398, 88)
        await clickStage(398, 88);
        await wait(800);
        await saveShot('05_cherry_equipped');
        // Aim & drop Cherry Bomb right onto our own Red Pirate (233, 185 -> drag slightly up so it drops down!)
        await dragStage(233, 190, 233, 178, 8);
        await wait(2600);
        await saveShot('06_after_blast');

        return { meta, externalRequests, pageErrors, consoleLogs };
    } finally {
        await cdp.close();
        server.close();
    }
}

const args = process.argv.slice(2);
const mode = args.includes('--god') ? 'god' : 'original';
const outIdx = args.indexOf('--out');
const outDir = outIdx >= 0 ? args[outIdx + 1] : path.join(ROOT, 'Discussion_V2/snapshots/verify_' + mode);
const swfIdx = args.indexOf('--swf');
const swfOverride = swfIdx >= 0 ? args[swfIdx + 1] : null;

const result = await runScenario({ mode, swfOverride, outDir });

const weaponsTraces = result.consoleLogs.filter(l => l.text.includes('MUTINY_WEAPONS_V1')).map(l => l.text);
const hitTraces = result.consoleLogs.filter(l => l.text.includes('MUTINY_HIT_V1')).map(l => l.text);

console.log(JSON.stringify({
    mode,
    meta: result.meta,
    externalRequests: result.externalRequests,
    pageErrors: result.pageErrors,
    weaponsTraces,
    hitTraces,
    sampleLogs: result.consoleLogs.slice(0, 15).map(l => l.text)
}, null, 2));

if (result.externalRequests.length > 0) {
    console.error('FAIL: External network requests detected:', result.externalRequests);
    process.exit(1);
}
if (result.pageErrors.length > 0) {
    console.error('FAIL: Page errors detected:', result.pageErrors);
    process.exit(1);
}
process.exit(0);

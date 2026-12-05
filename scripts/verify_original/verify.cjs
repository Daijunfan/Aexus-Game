'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const http = require('node:http');
const { execFileSync } = require('node:child_process');
const { parseArgs } = require('node:util');
const { setTimeout: wait } = require('node:timers/promises');
const { installPump } = require('./stepped.cjs');
const { Fighter, combatRevision } = require('./fighter.cjs');
const playerRoot = path.resolve(__dirname, '../../OriginalPlayer');

async function servePlayer(movie) {
    const assets = new Map([
        ['/', [path.join(playerRoot, 'index.html'), 'text/html']],
        ['/index.html', [path.join(playerRoot, 'index.html'), 'text/html']],
        ['/original.swf', [movie, 'application/x-shockwave-flash']]
    ]);
    for (const name of fs.readdirSync(playerRoot)) {
        if (name.endsWith('.js')) assets.set('/' + name, [path.join(playerRoot, name), 'text/javascript']);
    }
    for (const name of fs.readdirSync(path.join(playerRoot, 'player'))) {
        if (/\.(js|wasm)$/.test(name)) {
            assets.set('/player/' + name, [path.join(playerRoot, 'player', name),
                name.endsWith('.js') ? 'text/javascript' : 'application/wasm']);
        }
    }
    for (const [file] of assets.values()) fs.accessSync(file, fs.constants.R_OK);
    const server = http.createServer((req, res) => {
        const entry = assets.get(req.url.split('?')[0]);
        if (!entry) return res.writeHead(404).end();
        const stream = fs.createReadStream(entry[0]);
        stream.on('error', () => res.destroy());
        res.writeHead(200, { 'Content-Type': entry[1] });
        stream.pipe(res);
    });
    await new Promise((resolve, reject) => {
        server.once('error', reject);
        server.listen(0, '127.0.0.1', resolve);
    });
    return server;
}

function parseTrace(line) {
    const prefix = 'HOBO_OBS_V1 ';
    const index = line.indexOf(prefix);
    if (index < 0) return null;
    const state = {};
    for (const pair of line.slice(index + prefix.length).trim().split(/\s+/)) {
        const split = pair.indexOf('=');
        if (split < 1) continue;
        const key = pair.slice(0, split);
        const raw = pair.slice(split + 1);
        if (raw === 'true' || raw === 'false') state[key] = raw === 'true';
        else if (raw !== '' && Number.isFinite(Number(raw))) state[key] = Number(raw);
    }
    return Number.isInteger(state.scene) ? state : null;
}

class Input {
    constructor(page, record) {
        this.page = page;
        this.record = record;
        this.held = new Set();
    }
    async set(keys) {
        const next = new Set(keys);
        for (const key of this.held) {
            if (next.has(key)) continue;
            await this.page.keyboard.up(key);
            this.held.delete(key);
            this.record({ up: key });
        }
        for (const key of next) {
            if (this.held.has(key)) continue;
            await this.page.keyboard.down(key);
            this.held.add(key);
            this.record({ down: key });
        }
    }
    async releaseMouse() {
        if (this.mouseHeld) {
            await this.page.mouse.up();
            this.mouseHeld = false;
            this.record({ mouse: 'up' });
        }
    }
    async click(x, y, stepped) {
        await this.set([]);
        const box = await this.page.evaluate(() => {
            const r = window.hoboHost.player.getBoundingClientRect();
            return { x: r.x, y: r.y, w: r.width, h: r.height };
        });
        const scale = Math.min(box.w / 600, box.h / 450);
        if (!(scale > 0)) throw Error('Empty player bounds');
        const left = box.x + (box.w - 600 * scale) / 2 + x * scale;
        const top = box.y + (box.h - 450 * scale) / 2 + y * scale;
        if (stepped) {
            await this.page.mouse.move(left, top);
            await this.page.mouse.down();
            this.mouseHeld = true;
            this.record({ mouse: 'down', click: [x, y] });
        } else {
            await this.page.mouse.click(left, top, { delay: 90 });
            this.record({ click: [x, y] });
        }
    }
}

async function autoplay(page, out, deadline, stepped) {
    const events = path.join(out, 'events.jsonl');
    const mode = stepped ? 'host-stepped-25fps' : 'realtime';
    let tick = 0;
    const clock = () => stepped ? tick * 40 : Date.now();
    const record = detail => fs.appendFileSync(events, JSON.stringify({ at: Date.now(), ...(stepped ? { tick } : {}), ...detail }) + '\n');
    record({ mode, scenario: 'full-campaign', combatRevision });
    const input = new Input(page, record);
    // Root 7 is the authored checkpoint between adjacent gameplay sections.
    const route = [10, 7, 11, 7, 12, 7, 13, 8];
    let routeIndex = 0, finalLevel;
    const stages = [];
    let fighter = new Fighter();
    let state, lastSeen = clock(), lastSample = 0, scene = 0, entered = 0;
    let attempt = 1, nextClick = 0, activeLevel;
    let menuClicks = 0;
    const accept = line => {
        const entry = line.match(/^HOBO_SCENE_V1 scene=(\d+)$/);
        const incoming = entry ? { scene: Number(entry[1]) } : parseTrace(line);
        if (!incoming) return;
        lastSeen = clock();
        if (scene !== incoming.scene) {
            if (incoming.scene === 5) {
                stages.length = 0;
                routeIndex = 0;
                finalLevel = undefined;
            } else if (incoming.scene === route[routeIndex]) {
                routeIndex++;
            } else if (routeIndex || incoming.scene === 8 || incoming.scene > 10) {
                throw Error('Unexpected campaign transition ' + scene + ' -> ' + incoming.scene);
            }
            scene = incoming.scene;
            state = {};
            entered = lastSeen;
            nextClick = 0;
            menuClicks = 0;
            record({ scene, attempt });
            console.log('scene', scene, 'attempt', attempt);
        }
        if (entry) {
            state.scene = scene;
            return;
        }
        // The two observer clips can coexist. Lightweight menu events should
        // not erase gameplay coordinates already observed in the same scene.
        state = { ...state, ...incoming };
        if (scene >= 10 && scene <= 13 && Number.isFinite(incoming.x)) {
            if (Number.isFinite(incoming.y) && Number.isFinite(incoming.level)) {
                if (!stages.includes(scene)) stages.push(scene);
                if (scene === 13) finalLevel = incoming.level;
            }
            if (incoming.level !== activeLevel) {
                activeLevel = incoming.level;
                record({ level: activeLevel, state });
                console.log('level', activeLevel, 'hp', state.hp, 'attempt', attempt);
            }
        }
        if (lastSeen - lastSample > 500) {
            record({ observation: state });
            lastSample = lastSeen;
        }
        return scene >= 10 && Number.isFinite(incoming.x);
    };
    let observationError;
    const onConsole = msg => {
        const line = msg.text();
        if (!observationError && line.startsWith('M9TRACE ')) {
            try { accept(line.slice(8)); } catch (error) { observationError = error; }
        }
    };
    if (!stepped) page.on('console', onConsole);
    try {
        await page.waitForFunction(() => window.hoboHost?.error ||
            (window.hoboHost?.ready && window.hoboHost.player.ruffle().metadata),
            { polling: 75, timeout: 45000 });
        await page.evaluate(useSteps => {
            const host = window.hoboHost;
            if (host.error) throw Error(host.error);
            if (useSteps) {
                window.fastAudit.start();
            } else {
                host.player.ruffle().traceObserver = s => console.debug('M9TRACE ' + s);
                host.player.focus();
            }
        }, stepped);
        lastSeen = clock();
        let measured = 0, observed = 0;
        while (Date.now() < deadline) {
            if (stepped) {
                const lines = await page.evaluate(() => window.fastAudit.step());
                tick++;
                let frames = 0;
                for (const line of lines) if (accept(line)) frames++;
                await input.releaseMouse();
                if (clock() - entered > 160 && scene >= 10 && state?.hp > 0 && Number.isFinite(state.x)) {
                    measured++;
                    observed += frames;
                    if (measured === 100) {
                        record({ sampledSteps: measured, observedFrames: observed });
                        if (observed < 96 || observed > 104) throw Error('Original frame cadence ' + observed + '/100');
                        measured = observed = 0;
                    }
                } else {
                    measured = observed = 0;
                }
            } else {
                await wait(85);
            }
            const now = clock();
            if (observationError) throw observationError;
            if (now - lastSeen > 8000) throw Error('No fresh read-only movie observations');
            if (!state) continue;
            if (scene === 8) {
                await input.set([]);
                if (routeIndex !== route.length || stages.join(',') !== '10,11,12,13' ||
                    finalLevel !== 20.4) {
                    throw Error('Ending scene without a continuous four-stage campaign and final wave');
                }
                if (!Number.isInteger(state.outro) || state.outro < 1) {
                    if (now - entered > 8000) throw Error('No authored ending frame observed');
                    continue;
                }
                await page.screenshot({ path: path.join(out, 'ending.png') });
                const result = { reachedEnding: true, fullCampaign: true, mode, ...(stepped ? { tick } : {}), scene, outro: state.outro, stages: [...stages],
                    finalWave: finalLevel, route, combatRevision, attempt };
                record(result);
                return result;
            }
            if (scene >= 10 && scene <= 13) {
                if (!stepped || tick % 2 === 0) await input.set(fighter.keys(state));
                continue;
            }
            await input.set([]);
            if (now < nextClick) continue;
            const age = now - entered;
            let point;
            if (scene === 1 && age > 1200) point = [235, 332];
            if (scene === 9 && (state.menu >= 15 || age > 1800)) point = [92, 223];
            if (scene === 6 && (state.difficulty >= 15 || age > 1800)) point = [300, 108];
            if (scene === 3 && age > 1200) point = [515, 423];
            if (scene === 5 && age > 3000) {
                if (!menuClicks) {
                    await page.screenshot({ path: path.join(out, 'death-' + attempt + '.png') });
                    if (++attempt > 8) throw Error('Eight campaigns ended in Game Over');
                    activeLevel = undefined;
                    fighter = new Fighter();
                }
                point = [301, 335];
            }
            // Checkpoints advance by themselves. A skipped click is retried
            // only while the same authored menu remains visible.
            if (point && menuClicks < 6) {
                menuClicks++;
                nextClick = now + 1200;
                await input.click(...point, stepped);
            }
            if (age > 75000) throw Error('Menu did not advance: root ' + scene);
        }
        throw Error('Campaign time budget expired at ' + JSON.stringify(state));
    } finally {
        if (!stepped) page.off('console', onConsole);
        await input.releaseMouse().catch(() => {});
        await input.set([]).catch(() => {});
    }
}

async function main() {
    const { values } = parseArgs({ options: {
        out: { type: 'string' }, minutes: { type: 'string', default: '60' },
        chrome: { type: 'string', default: process.env.CHROME_PATH ||
            '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' },
        help: { type: 'boolean' }, stepped: { type: 'boolean', default: false }
    } });
    if (values.help) {
        console.log('node verify.cjs [--stepped] [--out NEW_OR_EMPTY_DIR] [--minutes 60] [--chrome PATH]');
        return;
    }
    const minutes = Number(values.minutes);
    if (!Number.isFinite(minutes) || minutes <= 0) throw Error('--minutes must be positive');
    const { default: puppeteer } = await import('puppeteer-core');
    const out = values.out ? path.resolve(values.out) : fs.mkdtempSync(path.join(os.tmpdir(), 'hobo-original-'));
    fs.mkdirSync(out, { recursive: true });
    if (fs.readdirSync(out).length) throw Error('Evidence directory must be empty: ' + out);
    const events = path.join(out, 'events.jsonl');
    fs.writeFileSync(events, '', { flag: 'wx' });
    console.log('Evidence:', out);
    const movie = path.join(out, 'observed.swf');
    let browser, page, server;
    try {
        execFileSync('python3', [path.join(__dirname, 'observer.py'), '--out', movie], { stdio: 'inherit' });
        server = await servePlayer(movie);
        browser = await puppeteer.launch({ executablePath: values.chrome, headless: true,
            args: ['--mute-audio', '--disable-background-timer-throttling', '--disable-renderer-backgrounding'] });
        page = await browser.newPage();
        await page.setViewport({ width: 600, height: 450, deviceScaleFactor: 2 });
        if (values.stepped) await page.evaluateOnNewDocument(installPump);
        await page.goto('http://127.0.0.1:' + server.address().port + '/', { waitUntil: 'domcontentloaded' });
        const result = await autoplay(page, out, Date.now() + minutes * 60000, values.stepped);
        fs.writeFileSync(path.join(out, 'result.json'), JSON.stringify(result, null, 2) + '\n');
        console.log(JSON.stringify(result));
    } catch (error) {
        if (page) await page.screenshot({ path: path.join(out, 'incomplete.png') }).catch(() => {});
        fs.writeFileSync(path.join(out, 'result.json'), JSON.stringify({
            reachedEnding: false, mode: values.stepped ? 'host-stepped-25fps' : 'realtime', combatRevision, error: String(error)
        }, null, 2) + '\n');
        throw error;
    } finally {
        try { if (browser) await browser.close(); }
        finally { if (server) server.close(); }
    }
}

main().catch(error => { console.error(error); process.exitCode = 1; });

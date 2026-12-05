'use strict';

// Verify the shipped host, then replay the menu inputs against the exact bundled movie.
// The observed run additionally records health writes, HP per frame and combat progress.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const http = require('node:http');
const crypto = require('node:crypto');
const { execFileSync } = require('node:child_process');
const { parseArgs } = require('node:util');
const { installPump } = require('./stepped.cjs');
const { Fighter } = require('./fighter.cjs');

const episodes = Array.from({length: 7}, (_, i) => 'hobo' + (i + 1));
const difficulties = {
    easy: { value: -1, point: [300, 108], damage: 1 },
    normal: { value: 0, point: [300, 175], damage: 1 },
    hard: { value: 1, point: [300, 242], damage: 2 },
};
const menus = {
    1: [[235,332], [300,330], [300,355], [300,380]],
    9: [[92,223], [90,245], [110,250], [300,230]],
    3: [[515,423], [560,425], [548,405], [565,392]],
};
const hash = bytes => crypto.createHash('sha256').update(bytes).digest('hex');
const save = (file, value) => fs.writeFileSync(file, JSON.stringify(value, null, 2) + '\n');

function parseTrace(line) {
    const [event, ...tokens] = line.split(/\s+/);
    const values = {};
    for (const token of tokens) {
        const [key, value] = token.split('=');
        if (value === 'true' || value === 'false') values[key] = value === 'true';
        else if (value && Number.isFinite(Number(value))) values[key] = Number(value);
    }
    return {event, values};
}

async function serve(root, route, movie) {
    const files = new Map();
    for (const dir of ['', 'player']) {
        for (const name of fs.readdirSync(path.join(root, dir))) {
            const mime = {'.js':'text/javascript','.wasm':'application/wasm','.html':'text/html'}[path.extname(name)];
            if (mime) files.set('/' + (dir ? 'player/' : '') + name, [path.join(root, dir, name),mime]);
        }
    }
    files.set('/' + route, [movie, 'application/x-shockwave-flash']);
    let servedHash = null;
    const server = http.createServer((req, res) => {
        const url = new URL(req.url, 'http://127.0.0.1');
        const entry = files.get(url.pathname);
        if (!entry) { res.writeHead(404).end(); return; }
        const bytes = fs.readFileSync(entry[0]);
        if (entry[0] === movie) servedHash = hash(bytes);
        res.writeHead(200, {'Content-Type':entry[1], 'Cache-Control':'no-store'}).end(bytes);
    });
    await new Promise((resolve, reject) => server.once('error', reject).listen(0, '127.0.0.1', resolve));
    return {origin:'http://127.0.0.1:' + server.address().port, servedHash:() => servedHash,
        close() {server.closeAllConnections(); server.close();}};
}

async function visit(browser, root, edition, mode, movie, audit) {
    const route = edition === 'hobo1' && mode === 'original' ? 'original.swf' : 'editions/' + edition + '/' + mode + '.swf';
    const server = await serve(root, route, movie);
    const page = await browser.newPage();
    const errors = [];
    try {
        page.on('pageerror', error => errors.push(error.message));
        page.on('console', msg => {if (msg.type() === 'error') errors.push(msg.text());});
        page.on('popup', popup => {errors.push('Unexpected popup'); popup.close().catch(() => {});});
        await page.setRequestInterception(true);
        page.on('request', req => {
            const url = req.url();
            if (url.startsWith(server.origin + '/') || url.startsWith('data:') || url.startsWith('blob:')) {
                req.continue().catch(() => {});
            } else {
                errors.push('External request ' + url);
                req.abort().catch(() => {});
            }
        });
        await page.setViewport({width:600, height:450, deviceScaleFactor:2});
        await page.evaluateOnNewDocument(installPump);
        await page.evaluateOnNewDocument(() => {window.hoboSilent = true;});
        await page.goto(server.origin + '/index.html?edition=' + edition + '&mode=' + mode, {waitUntil:'domcontentloaded'});
        await page.waitForFunction(() => window.hoboHost?.error || (window.hoboHost?.ready && window.hoboHost.player.ruffle().metadata),
            {polling:50, timeout:45000});
        const binding = await page.evaluate(() => {
            const h = window.hoboHost;
            if (h.error) throw Error(h.error);
            window.fastAudit.start();
            return {edition:h.edition, mode:h.mode, source:h.source, volume:h.player.ruffle().volume,
                fps:h.player.ruffle().metadata.frameRate};
        });
        if (binding.edition !== edition || binding.mode !== mode || binding.source !== './' + route ||
            binding.volume !== 0 || binding.fps !== 25) throw Error('Incorrect binding ' + JSON.stringify(binding));
        const sha256 = hash(fs.readFileSync(movie));
        if (server.servedHash() !== sha256) throw Error('Unexpected HTTP movie bytes');
        return {page, errors, binding, sha256, audit, close:async () => {try {await page.close();} finally {server.close();}}};
    } catch (error) {
        try {await page.close();} finally {server.close();} throw error;
    }
}

async function image(page, dest) {
    const data = await page.screenshot({path:dest});
    const thumb = await page.evaluate(async b64 => {
        const bytes = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
        const bitmap = await createImageBitmap(new Blob([bytes], {type:'image/png'}));
        if (bitmap.width !== 1200 || bitmap.height !== 900) throw Error('Unexpected 2x screenshot size');
        const canvas = new OffscreenCanvas(32,24);
        const ctx = canvas.getContext('2d');
        ctx.drawImage(bitmap,0,0,32,24); bitmap.close();
        return Array.from(ctx.getImageData(0,0,32,24).data).filter((_, i) => i % 4 !== 3);
    }, Buffer.from(data).toString('base64'));
    if (thumb.filter(x => x > 32).length < thumb.length * .08 || Math.max(...thumb) - Math.min(...thumb) < 30) {
        throw Error('Blank or nearly monochrome frame: ' + dest);
    }
    return thumb;
}

async function click(page, xy) {
    await page.mouse.move(...xy);
    await page.mouse.down();
    await step(page, 2);
    await page.mouse.up();
}
const lastCheckpoints = {
    hobo1: 'PUSSYCAT', hobo2: 'PRISONBREAK', hobo3: 'GUNS', hobo4: 'CITYJUNGLE',
    hobo5: 'CLONEWARS', hobo6: 'POOP', hobo7: 'ALMIGHTY'
};
async function submitCheckpoint(page, password) {
    await click(page, [260, 375]);
    await step(page, 2);
    await page.keyboard.type(password.toLowerCase());
    await step(page, 2);
    await click(page, [370, 375]);
    await step(page, 2);
    return 10;
}

function step(page, count) {
    return page.evaluate(n => {
        const traces = [];
        for (let i = 0; i < n; i++) traces.push(window.fastAudit.step());
        return traces;
    }, count);
}
function nearest(s) {
    const candidates = [];
    for (let i=1;i<=5;i++) {
        const e = 'e' + i;
        if (s[e+'hp'] > 0 && s[e+'visible'] !== false && Number.isFinite(s[e+'x']) && Number.isFinite(s[e+'y'])) {
            candidates.push({x:s[e+'x'], y:s[e+'y'], alive:s[e+'alive'], slot:i});
        }
    }
    const cost = p => Math.abs(s.x-p.x) + 1.4*Math.abs(s.y-p.y);
    return candidates.sort((a,b) => cost(a)-cost(b))[0];
}
async function setKeys(page, held, keys) {
    const next = new Set(keys);
    for (const key of held) if (!next.has(key)) await page.keyboard.up(key);
    for (const key of next) if (!held.has(key)) await page.keyboard.down(key);
    return next;
}

async function observe(run, dir, edition, mode, menuMap, captureOnly, difficulty, requiredHits, lastCheckpoint) {
    const selected = difficulties[difficulty];
    const {page,errors} = run;
    let scene = 0, entered = 0, tick = 0, state = {}, last = {}, menuAttempts = 0;
    let held = new Set(), fighting = false, started = 0, first, distinctHitTicks = 0, lastHitTick = -1;
    let movement = false, attacked = false, attackPose = false, killed = false, minHP = Infinity, maxHP = -Infinity;
    let punchIssued = false, damagedEnemy = false, observedFrames = 0, phase = 'engage';
    let cover, battle, coverTick, battleTick, submitted = false;
    const hits = [], sceneHistory = [], clicks = [], openingKeys = [];
    const fighter = new Fighter();
    const journal = fs.openSync(path.join(dir, 'events.jsonl'), 'wx');
    const record = value => fs.writeSync(journal, JSON.stringify({tick,...value}) + '\n');
    const sceneAt = value => {
        if (!Number.isInteger(value) || scene === value) return;
        scene = value; entered = tick; menuAttempts = 0; sceneHistory.push(value); record({scene});
        if (fighting && scene === 5) throw Error('Game Over during combat');
    };
    const receive = line => {
        const {event, values:s} = parseTrace(line);
        if (event === 'HOBO_HIT_V1') {
            if (!Number.isInteger(s.hp) || !Number.isInteger(s.sprite) || !Number.isInteger(s.frame) ||
                s.attempted !== selected.damage) throw Error('Unexpected damage trace: ' + line);
            if (mode === 'god' && s.hp !== 30) throw Error('HP changed at the damage write: ' + line);
            if (fighting) {
                hits.push({tick, ...s});
                record({hit:s});
                if (lastHitTick !== tick) distinctHitTicks++;
                lastHitTick = tick;
            }
            return;
        }
        if (event !== 'HOBO_OBS_V1' && event !== 'HOBO_SCENE_V1') return;
        sceneAt(s.scene);
        if (event !== 'HOBO_OBS_V1') return;
        if (scene < 10 || scene > 13 || !Number.isFinite(s.hp) || !Number.isFinite(s.x)) return;
        if (s.diff !== selected.value) {
            throw Error('Expected ' + difficulty + ' difficulty (' + selected.value + '), observed ' + String(s.diff));
        }
        if (!fighting) {
            if (scene !== (lastCheckpoint ? 13 : 10)) throw Error('Unexpected starting chapter: ' + scene);
            fighting = true; started = tick; first = s; record({initial:s});
            if (s.hp !== 30) throw Error('Expected full HP at combat entry, observed ' + s.hp);
        }
        observedFrames++;
        minHP = Math.min(minHP,s.hp); maxHP = Math.max(maxHP,s.hp);
        if (mode === 'god' && s.hp !== 30) throw Error('God-mode health changed to ' + s.hp);
        if (s.hp <= 0) throw Error('Player died');
        last = state; state = s;
        if (tick % 12 === 0) record({state:s});
        if (held.size && [...held].some(k => k.startsWith('Arrow')) && (Math.abs(s.x-first.x) > 5 || Math.abs(s.y-first.y) > 5)) movement = true;
        if (punchIssued && last.pose !== undefined && s.pose !== last.pose) attackPose = true;
        for (let i=1;i<=5;i++) {
            const e='e'+i, prev=last[e+'hp'], hp=s[e+'hp'];
            if (!punchIssued || !Number.isFinite(prev) || prev <= 0) continue;
            if (Number.isFinite(hp) && hp < prev) {damagedEnemy = true; record({enemy:i,from:prev,to:hp});}
            if ((Number.isFinite(hp) && hp <= 0) || (last[e+'alive'] === true && s[e+'alive'] === false && damagedEnemy)) {
                if (!killed) record({defeated:i}); killed=true;
            }
        }
    };
    try {
        while (tick < 6500) {
            const batch = await step(page, fighting ? 2 : 4);
            for (const lines of batch) {tick++; for (const line of lines) receive(line);}
            if (errors.length) throw Error(errors.join('\n'));
            if (!fighting) {
                if (scene === 9 && !cover && tick-entered >= 40) {
                    coverTick = tick; cover = await image(page,path.join(dir,'observed-title.png'));
                }
                const targets = menuMap[scene];
                const age = tick-entered;
                if (lastCheckpoint && scene === 6 && age >= 40 && !submitted) {
                    const password = lastCheckpoints[edition];
                    clicks.push({tick, password, scene});
                    record({password, scene});
                    tick += await submitCheckpoint(page, password);
                    submitted = true;
                    continue;
                }
                if (targets && age >= 52 + menuAttempts*55) {
                    const xy=targets[menuAttempts % targets.length];
                    clicks.push({tick,xy,scene}); record({click:xy,scene});
                    await click(page,xy); tick+=2; menuAttempts++;
                }
                if (age > 1000 || (!scene && tick > 250)) throw Error('Menu blocked at scene ' + scene);
                continue;
            }
            if (!battle && tick-started >= 60) {battleTick=tick; battle=await image(page,path.join(dir,'observed-gameplay.png'));}
            if (captureOnly && battle && cover) break;
            if ((mode === 'original' ? minHP < 30 && hits.length > 0 : distinctHitTicks >= requiredHits) && phase !== 'fight') {
                phase='fight'; record({phase});
            }
            if (phase === 'fight' && battle && cover && movement && attacked && attackPose && damagedEnemy && killed) break;
            let keys;
            const target=nearest(state), age=tick-started;
            if (phase === 'fight' || !target) keys=fighter.keys(state);
            else if (target.alive === false || age < 35) keys=fighter.keys(state);
            else {
                // Bring the player into the enemy's lane and deliberately let attacks land.
                const dx=target.x-state.x, dy=target.y-state.y;
                keys=[];
                if (Math.abs(dx)>32) keys.push(dx>0?'ArrowRight':'ArrowLeft');
                if (Math.abs(dy)>5) keys.push(dy>0?'ArrowDown':'ArrowUp');
                // A stunned or blocking enemy can remain in reach without attacking.
                // Reposition and fight through the group if the last incoming hit is stale.
                const stale = tick - (lastHitTick < 0 ? started : lastHitTick);
                if (stale > 115) {
                    const cycle = (stale - 115) % 180;
                    if (cycle < 35) keys = [state.x > 300 ? 'ArrowLeft' : 'ArrowRight', 'ArrowUp'];
                    else if (cycle < 125) keys = fighter.keys(state);
                } else if (age % 200 < 20 && Math.abs(dx)<100 && !hits.length) {
                    keys=fighter.keys(state);
                }
            }
            if (keys.includes('a') || keys.includes('s')) {attacked=true; punchIssued=true;}
            if (keys.join() !== [...held].join()) {
                record({keys});
                if (!battle) openingKeys.push({tick,keys});
            }
            held=await setKeys(page,held,keys);
        }
        const result={edition,mode,difficulty,startingChapter:lastCheckpoint ? 4 : 1,observedDifficulty:state.diff,requiredGodHitTicks:requiredHits,distinctHitTicks,sceneHistory,observedFrames,minHP,maxHP,hits,movement,attacked,attackPose,damagedEnemy,killed,coverTick,battleTick,clicks};
        if (!cover || !battle) throw Error('Missing menu/combat evidence ' + JSON.stringify(result));
        if (!captureOnly && (!(mode==='god' ? distinctHitTicks>=requiredHits && minHP===30 && maxHP===30 : minHP<30 && hits.length>0) ||
            !movement || !attacked || !attackPose || !damagedEnemy || !killed)) throw Error('Combat evidence incomplete ' + JSON.stringify(result));
        return {result,cover,battle,openingKeys};
    } finally {
        fs.closeSync(journal);
        await setKeys(page,held,[]).catch(()=>{});
    }
}

async function replay(run, dir, observed) {
    const r=observed.result, {page,errors}=run;
    const events = r.clicks.map(c=>({...c,kind:'click'}));
    events.push(...observed.openingKeys.map(k=>({...k,kind:'keys'})));
    events.push({tick:r.coverTick,kind:'cover'},{tick:r.battleTick,kind:'gameplay'});
    events.sort((a,b)=>a.tick-b.tick);
    let tick=0, held=new Set();
    const diffs={};
    for (const event of events) {
        while (tick<event.tick) {
            const n=Math.min(12,event.tick-tick);
            await step(page,n);tick+=n;
        }
        if (event.password) tick += await submitCheckpoint(page, event.password);
        else if (event.kind==='click') { await click(page,event.xy);tick+=2; }
        else if (event.kind==='keys') held=await setKeys(page,held,event.keys);
        else {
            const thumb=await image(page,path.join(dir,event.kind+'.png'));
            const ref=event.kind==='cover'?observed.cover:observed.battle;
            const difference=ref.reduce((sum,c,i)=>sum+Math.abs(c-thumb[i]),0)/ref.length;
            diffs[event.kind]=Number(difference.toFixed(2));
            if (difference>(event.kind==='cover'?15:35)) throw Error('Shipped frame differs from observed '+event.kind+': '+difference);
        }
    }
    if (errors.length) throw Error(errors.join('\n'));
    return diffs;
}

async function main() {
    const {values}=parseArgs({options:{
        out:{type:'string'}, player:{type:'string',default:path.resolve(__dirname,'../../OriginalPlayer')},
        edition:{type:'string'},mode:{type:'string'},menus:{type:'string'},
        difficulty:{type:'string',default:'easy'},hits:{type:'string',default:'3'},
        chrome:{type:'string',default:process.env.CHROME_PATH||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'},
        'last-checkpoint':{type:'boolean', default:false},
        'capture-only':{type:'boolean', default:false}
    }});
    const requiredHits = Number(values.hits);
    if (!Object.hasOwn(difficulties, values.difficulty) || !Number.isSafeInteger(requiredHits) || requiredHits < 3) {
        throw Error('Expected --difficulty easy|normal|hard and --hits N (integer, at least 3)');
    }
    const root=path.resolve(values.player);
    const out=values.out?path.resolve(values.out):fs.mkdtempSync(path.join(os.tmpdir(),'hobo-collection-'));
    fs.mkdirSync(out,{recursive:true});
    if (fs.readdirSync(out).length) throw Error('Evidence directory must be empty: '+out);
    const editions=values.edition?[values.edition]:episodes;
    const modes=values.mode?[values.mode]:['original','god'];
    if (editions.some(e=>!episodes.includes(e)) || modes.some(m=>!['god','original'].includes(m))) throw Error('Invalid edition or mode');
    const coordinates=values.menus?JSON.parse(fs.readFileSync(values.menus,'utf8')):{};
    const {default:puppeteer}=await import('puppeteer-core');
    const browser=await puppeteer.launch({executablePath:values.chrome,headless:true,
        args:['--mute-audio','--disable-background-timer-throttling','--disable-renderer-backgrounding']});
    const results=[];
    console.log('Evidence:',out);
    try {
        for (const edition of editions) for (const mode of modes) {
            const dir=path.join(out,edition+'-'+mode);
            fs.mkdirSync(dir);
            const bytes=edition==='hobo1' && mode==='original'?path.join(root,'original.swf'):path.join(root,'editions',edition,mode+'.swf');
            const instrumented=path.join(dir,'observed.swf');
            let run;
            try {
                execFileSync('python3',[path.join(__dirname,'collection_observer.py'),'--source',bytes,'--out',instrumented,'--edition',edition]);
                run=await visit(browser,root,edition,mode,instrumented,true);
                const menuMap = {...menus, ...coordinates[edition], 6: [difficulties[values.difficulty].point]};
                const observed = await observe(run, dir, edition, mode, menuMap, values['capture-only'], values.difficulty, requiredHits, values['last-checkpoint']);
                const observedSha=run.sha256;
                await run.close();run=null;
                run=await visit(browser,root,edition,mode,bytes,false);
                const frameDifference=await replay(run,dir,observed);
                const result={...observed.result,passed:!values['capture-only'],captureOnly:values['capture-only'],
                    sourceSha256:run.sha256,observedSha256:observedSha,binding:run.binding,frameDifference,consoleErrors:run.errors};
                save(path.join(dir,'result.json'),result);results.push(result);
                console.log(edition,mode,result.captureOnly?'CAPTURED':'PASS',result.minHP,result.hits.length);
            } catch (err) {
                if (run) await run.page.screenshot({path:path.join(dir,'incomplete.png')}).catch(()=>{});
                const result={edition,mode,passed:false,error:String(err)};
                save(path.join(dir,'result.json'),result);results.push(result);
                console.error(edition,mode,result.error);process.exitCode=1;
            } finally {
                if (run) await run.close();
            }
        }
    } finally { await browser.close(); save(path.join(out,'result.json'),results); }
}
// Chrome is closed and result files have been written synchronously when main resolves.
// Some Chrome/Node combinations keep transport timers alive after browser.close().
main().then(() => process.exit(process.exitCode ?? 0), error => {
    console.error(error);
    process.exit(1);
});

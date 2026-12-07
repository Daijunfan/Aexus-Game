"use strict";
const {startServer, CHROME} = require("./manager_verify.cjs");
const puppeteer = require("puppeteer-core");

async function main() {
    const {server,port} = await startServer(process.argv[2]);
    const browser = await puppeteer.launch({executablePath:CHROME,headless:true,args:["--mute-audio","--disable-background-networking"]});
    try {
        for (const [game,frame] of Object.entries(JSON.parse(process.argv[3]))) {
            const page = await browser.newPage();
            try {
                await page.setRequestInterception(true);
                page.on("request", req => /^(http:\/\/127\.0\.0\.1:|blob:|data:)/.test(req.url()) ? req.continue() : req.abort());
                await page.evaluateOnNewDocument(() => { window.tankSilent=true; window.tankStartMuted=true; });
                await page.goto(`http://127.0.0.1:${port}/index.html?game=${game}`);
                await page.waitForFunction(() => window.tankHost?.ready);
                const probe = value => page.evaluate(n => window.tankHost.player.ruffle().callExternalInterface("tankEffectProbe",n),value);
                if (Array.isArray(frame)) {
                    const toggle=(id,on)=>page.evaluate((id,on)=>window.tankHost.setCheat(id,on),id,on);
                    for (const [index,guard] of frame.entries()) {
                        if (await probe(index)!==13 || !await toggle(guard.option,true) || await probe(index)!==guard.on ||
                            !await toggle(guard.option,false) || await probe(index)!==13) {
                            throw Error(game+" AVM2 scalar guard "+JSON.stringify(guard));
                        }
                    }
                    console.log(game,"pass",frame.length,"AVM2 arithmetic guards");
                    continue;
                }
                await probe(frame);
                await new Promise(resolve => setTimeout(resolve,250));
                const result = await probe(0);
                console.log(game,result);
                if (result !== "pass") process.exitCode=1;
            } finally { await page.close(); }
        }
    } finally { await browser.close(); server.close(); }
}
main().catch(err=>{ console.error(err); process.exitCode=1; });

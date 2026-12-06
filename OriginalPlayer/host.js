"use strict";

window.RufflePlayer = window.RufflePlayer || {};
window.RufflePlayer.config = {
    publicPath: "./player/",
    autoplay: "on",
    unmuteOverlay: "hidden",
    splashScreen: false,
    polyfills: false,
    allowScriptAccess: true,
    allowNetworking: "all",
    openUrlMode: "deny",
    urlRewriteRules: [
        [/^https?:\/\/(?:[\w.-]+\.)?(?:mochibot\.com|cpmstar\.com|armorgames\.com)\/[^?#]*\.swf(?:[?#].*)?$/i,
            new URL("./offline-empty.swf", location.href).href],
        [/^https?:\/\/(?:[\w.-]+\.)?swfstats\.com\/.*$/i,
            new URL("./offline-response.txt", location.href).href]
    ],
    contextMenu: "off",
    letterbox: "on",
    quality: "high",
    backgroundColor: "#000000",
    preferredRenderer: "canvas",
    backgroundExecutionMode: window.tankSilent ? "mainThread" : "none"
};

window.addEventListener("DOMContentLoaded", async () => {
    const stage = document.getElementById("stage");
    const query = new URLSearchParams(location.search);
    const requestedGame = query.get("game") || query.get("edition") || "";
    const mode = query.get("mode") || "original";

    const host = window.tankHost = {
        game: requestedGame,
        mode,
        runtime: "swf",
        source: "",
        ready: false,
        error: null,
        entry: null,
        player: null,
        setMuted(value) {
            return Boolean(value || window.tankSilent);
        },
        mute() {
            return Boolean(window.tankSilent);
        },
        restart() {
            location.reload();
        },
        getCanvas() {
            return null;
        },
        getMeta() {
            return { width: 0, height: 0, frameRate: 0, runtime: host.runtime };
        }
    };

    function normalizeRelativePath(path) {
        if (!path || typeof path !== "string") return "";
        if (path.startsWith("./") || path.startsWith("/")) return path;
        return "./" + path;
    }

    function showError(message) {
        host.error = String(message);
        host.ready = false;
        stage.textContent = "无法载入游戏 · " + host.error;
        stage.id = "error";
    }

    async function loadCatalog() {
        const response = await fetch("./catalog.json", { cache: "no-store" });
        if (!response.ok) {
            throw new Error(`无法读取 catalog.json (HTTP ${response.status})`);
        }
        const data = await response.json();
        if (Array.isArray(data)) return data;
        if (Array.isArray(data?.games)) return data.games;
        if (Array.isArray(data?.editions)) return data.editions;
        throw new Error("catalog.json 格式无效");
    }

    async function mountRuffle(entry, source, initialMuted) {
        if (!window.RufflePlayer || typeof window.RufflePlayer.newest !== "function") {
            throw new Error("离线 Ruffle 运行时未就绪");
        }
        const player = window.RufflePlayer.newest().createPlayer();
        player.tabIndex = 0;
        stage.innerHTML = "";
        stage.appendChild(player);

        const api = player.ruffle();
        let muted = Boolean(initialMuted || window.tankSilent);

        function setMuted(value) {
            muted = Boolean(value || window.tankSilent);
            api.volume = muted ? 0 : 1;
            window.tankAudioBridge?.setMuted?.(muted);
            return muted;
        }

        function setPaused(paused) {
            if (paused) {
                if (api.isPlaying) api.suspend();
            } else {
                api.resume();
            }
        }

        function getCanvas() {
            return player.shadowRoot?.querySelector("canvas")
                || player.querySelector("canvas")
                || null;
        }

        function getMeta() {
            const meta = api.metadata || {};
            const fallbackW = Array.isArray(entry.stageSize) ? entry.stageSize[0] : 800;
            const fallbackH = Array.isArray(entry.stageSize) ? entry.stageSize[1] : 600;
            return {
                width: Number(meta.width) || fallbackW,
                height: Number(meta.height) || fallbackH,
                frameRate: Number(meta.frameRate) || 30,
                runtime: "swf"
            };
        }

        Object.assign(host, {
            player,
            source,
            runtime: "swf",
            setMuted,
            mute() { return setMuted(!muted); },
            setPaused,
            restart() { location.reload(); },
            getCanvas,
            getMeta,
            getDebugState() {
                return {
                    game: entry.id,
                    mode: host.mode,
                    runtime: "swf",
                    source,
                    ready: host.ready,
                    muted
                };
            },
            key(key) {
                const upper = String(key).toUpperCase();
                const keyCode = upper.charCodeAt(0);
                const options = {
                    key,
                    code: upper.length === 1 && upper >= "A" && upper <= "Z" ? "Key" + upper : key,
                    keyCode,
                    which: keyCode,
                    bubbles: true,
                    composed: true
                };
                player.focus();
                player.dispatchEvent(new KeyboardEvent("keydown", options));
                setTimeout(() => player.dispatchEvent(new KeyboardEvent("keyup", options)), 60);
            }
        });

        const profile = entry.id === "tank-trouble" ? "tank_trouble"
            : entry.id === "ballistics-big-battle-tanks" ? "hotseat"
            : entry.id === "maze-super-tank" ? "super_tank"
            : ["bubble-tanks-1","bubble-tanks-2","awesome-tanks-2","bubble-tanks-arenas",
               "maze-wii-tanks","ballistics-power-tank"].includes(entry.id) ? "wasd" : "arrows";
        window.tankInput?.setKeyProfile(profile);

        player.addEventListener("loadedmetadata", () => setMuted(muted), { once: true });
        setMuted(muted);
        await api.load({ url: source, preferredRenderer: entry.id === "tank-2010" ? "wgpu-webgl" : "canvas" });
        setMuted(muted);
        const allBits = entry.liveOptions.reduce((bits, item) => bits | item.bit, 0);
        const configure = bits => api.callExternalInterface("tankConfigure", bits);
        function write(bits) {
            if (configure(bits) !== bits || configure(-1) !== bits) return false;
            host.mode = bits ? "god" : "original";
            return true;
        }
        host.setGod = on => write(on ? allBits : 0);
        host.setCheat = (id, on) => {
            const bit = entry.liveOptions.find(item => item.id === id)?.bit;
            const current = configure(-1);
            return bit && Number.isInteger(current) && write(on ? current | bit : current & ~bit);
        };
        host.getCheatState = () => {
            const bits = configure(-1);
            return { bits, active: Boolean(bits), enabled: entry.liveOptions.filter(o => o.bit & bits).map(o => o.id) };
        };
        api.resume();
        for (let attempt = 0; ; attempt++) {
            if (typeof player.tankConfigure === "function" && host.setGod(mode === "god")) break;
            if (attempt >= 280) throw new Error("游戏内实时开关未响应：" + entry.title);
            await new Promise(resolve => setTimeout(resolve, 50));
        }
        player.focus({ preventScroll: true });
        host.ready = true;
    }

    async function mountNes(entry, source, initialMuted) {
        const nesRuntime = window.tankNesHost || window.TankNesHost || window.nesHost || window.TankNes;
        const mountFn = nesRuntime?.mount
            || nesRuntime?.start
            || nesRuntime?.load
            || window.mountNesPlayer
            || window.startNesGame;

        if (typeof mountFn !== "function") {
            throw new Error("离线 NES 宿主模块 (nes-host.js) 未就绪");
        }

        const cheats = mode === "god" && Array.isArray(entry.nesCheats) ? entry.nesCheats : [];
        const options = {
            stage,
            entry,
            game: entry.id,
            source,
            romUrl: source,
            mode,
            godMode: mode === "god",
            cheats,
            nesCheats: cheats,
            silent: Boolean(window.tankSilent),
            muted: Boolean(initialMuted || window.tankSilent)
        };

        const instance = await mountFn.call(nesRuntime || window, options);

        // Preserve nes-host.js's full controller object (including frameCount getter,
        // stepFrames, readRam, writeRam, getCheatState, setController, setFocus).
        const current = (instance && typeof instance === "object") ? instance : (window.tankHost || host);
        const origSetMuted = typeof current.setMuted === "function" ? current.setMuted.bind(current) : null;
        if (origSetMuted) {
            current.setMuted = value => {
                const effective = origSetMuted(value);
                window.tankAudioBridge?.setMuted?.(effective);
                return effective;
            };
        }
        window.tankAudioBridge?.setMuted?.(Boolean(initialMuted || window.tankSilent));
        current.game = current.game || entry.id;
        if (!current.mode) current.mode = mode;
        current.runtime = "nes";
        current.source = current.source || source;
        current.entry = current.entry || entry;
        if (typeof current.getCanvas !== "function") {
            current.getCanvas = () => document.getElementById("nes-canvas") || stage.querySelector("canvas");
        }
        if (typeof current.getMeta !== "function") {
            current.getMeta = () => ({ width: 256, height: 240, frameRate: 60.0988, runtime: "nes" });
        }
        if (typeof current.getDebugState !== "function") {
            current.getDebugState = () => ({
                game: current.game,
                mode: current.mode,
                runtime: "nes",
                source: current.source,
                ready: current.ready,
                frameCount: current.frameCount ?? 0,
                cheats: typeof current.getCheatState === "function" ? current.getCheatState() : null
            });
        }
        if (current.ready !== false) {
            current.ready = true;
        }
        window.tankHost = current;
    }

    try {
        if (!["original", "god"].includes(mode)) {
            throw new Error(`未知的游戏模式：${mode}`);
        }
        const catalog = await loadCatalog();
        if (!catalog.length) {
            throw new Error("游戏目录为空");
        }
        const entry = requestedGame
            ? catalog.find(item => item.id === requestedGame)
            : catalog[0];
        if (!entry) {
            throw new Error(`未找到游戏：${requestedGame}`);
        }

        host.game = entry.id;
        host.entry = entry;
        host.runtime = entry.runtime === "nes" ? "nes" : "swf";
        document.title = `${entry.title || entry.englishTitle || entry.id} · Tank Classics`;

        const initialMuted = Boolean(window.tankSilent || window.tankStartMuted);

        if (host.runtime === "nes") {
            const source = normalizeRelativePath(entry.originalFile);
            if (!source) throw new Error(`游戏 ${entry.id} 缺少 originalFile 路径`);
            host.source = source;
            await mountNes(entry, source, initialMuted);
        } else {
            const rawFile = entry.godFile;
            const source = normalizeRelativePath(rawFile);
            if (!source) throw new Error(`游戏 ${entry.id} 缺少 SWF 路径`);
            host.source = source;
            await mountRuffle(entry, source, initialMuted);
        }
    } catch (error) {
        showError(error instanceof Error ? error.message : String(error));
    }
});

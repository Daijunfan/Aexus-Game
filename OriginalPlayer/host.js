"use strict";

(() => {
    const allowed = url => {
        try {
            const parsed = new URL(String(url), location.href);
            return parsed.origin === location.origin || parsed.protocol === "blob:" || parsed.protocol === "data:";
        } catch {
            return false;
        }
    };
    const origFetch = window.fetch;
    if (typeof origFetch === "function") {
        window.fetch = function(input, init) {
            const url = typeof input === "string" ? input : input?.url;
            if (!allowed(url)) {
                return Promise.reject(new TypeError("Offline mode blocked external fetch: " + url));
            }
            return origFetch.call(this, input, init);
        };
    }
    const origOpen = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(method, url, ...rest) {
        if (!allowed(url)) {
            this._mutinyBlocked = true;
            return origOpen.call(this, method, "data:text/plain,", ...rest);
        }
        this._mutinyBlocked = false;
        return origOpen.call(this, method, url, ...rest);
    };
})();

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
    contextMenu: "off",
    letterbox: "on",
    quality: "high",
    backgroundColor: "#000000",
    preferredRenderer: "canvas",
    spoofSwfUrl: "http://www.nitrome.com/games/mutiny/mutiny.swf",
    backgroundExecutionMode: window.mutinySilent ? "mainThread" : "none"
};

window.addEventListener("DOMContentLoaded", async () => {
    const stage = document.getElementById("stage");
    const query = new URLSearchParams(location.search);
    const initialMode = query.get("mode") ?? "original";
    const bootId = "boot-" + Date.now() + "-" + Math.random().toString(36).slice(2, 8);

    const defaultState = {
        frame: 0,
        gameType: 1,
        level: 1,
        infHP: false,
        infAmmo: false,
        allUnlocked: false,
        u1p: 1,
        u2p: 18,
        t1hp: -1,
        t2hp: -1,
        selHP: -1,
        selWeaps: -1,
        selInf: -1,
        blockedHits: 0,
        normalHits: 0,
        reloadGen: 1
    };

    const host = window.mutinyHost = {
        mode: initialMode,
        bootId,
        source: "./live.swf",
        ready: false,
        bridgeReady: false,
        state: { ...defaultState }
    };

    const notifyNative = state => {
        try {
            window.webkit?.messageHandlers?.mutinyState?.postMessage(state);
        } catch {}
    };

    const applyRawState = raw => {
        if (!raw) return host.state;
        try {
            const parsed = typeof raw === "string" ? JSON.parse(raw) : raw;
            if (parsed && typeof parsed === "object") {
                host.state = { ...host.state, ...parsed };
                host.mode = (host.state.infHP && host.state.infAmmo) ? "god" : "original";
                host.bridgeReady = true;
                notifyNative(host.state);
            }
        } catch {}
        return host.state;
    };

    window.__mutinyOnAVM1State = raw => {
        applyRawState(raw);
        return true;
    };

    try {
        if (!["original", "god"].includes(initialMode)) {
            throw Error("未知的游戏模式: " + initialMode);
        }
        const player = window.RufflePlayer.newest().createPlayer();
        player.tabIndex = 0;
        stage.appendChild(player);
        const api = player.ruffle();
        let muted = Boolean(window.mutinySilent || window.mutinyStartMuted);

        function setMuted(value) {
            muted = Boolean(value || window.mutinySilent);
            api.volume = muted ? 0 : 1;
            return muted;
        }

        function callBridge(cmd, arg = "") {
            const raw = api.callExternalInterface("mutinyBridge", String(cmd), String(arg));
            return applyRawState(raw);
        }

        Object.assign(host, {
            player,
            setMuted,
            mute() { return setMuted(!muted); },
            getState() { return callBridge("getState", ""); },
            setInfiniteHealth(enabled) { return callBridge("setInfHP", enabled ? "1" : "0"); },
            toggleInfiniteHealth() { return callBridge("setInfHP", host.state.infHP ? "0" : "1"); },
            setInfiniteAmmo(enabled) { return callBridge("setInfAmmo", enabled ? "1" : "0"); },
            toggleInfiniteAmmo() { return callBridge("setInfAmmo", host.state.infAmmo ? "0" : "1"); },
            setAllLevelsUnlocked(enabled) { return callBridge("setAllLevels", enabled ? "1" : "0"); },
            toggleAllLevelsUnlocked() { return callBridge("setAllLevels", host.state.allUnlocked ? "0" : "1"); },
            unlockAllLevels() { return callBridge("setAllLevels", "1"); },
            setGodMode(enabled) { return callBridge("setGod", enabled ? "1" : "0"); },
            toggleGodMode() {
                const next = !(host.state.infHP && host.state.infAmmo);
                return callBridge("setGod", next ? "1" : "0");
            },
            async jumpTo(target) {
                const s = String(target);
                const cur = callBridge("getState", "");
                if (cur.frame === 120 && /^[0-9]+$/.test(s)) {
                    const lv = Number(s);
                    callBridge("jump", lv <= 15 ? "map1p" : "map2p");
                    await new Promise(r => setTimeout(r, 60));
                }
                return callBridge("jump", s);
            },
            isPlaying() { return Boolean(api.isPlaying); },
            restart() { location.reload(); }
        });

        player.addEventListener("loadedmetadata", () => setMuted(muted), { once: true });
        setMuted(muted);
        await api.load({
            url: "./live.swf",
            base: "./",
            allowScriptAccess: true,
            allowNetworking: "all",
            openUrlMode: "deny",
            spoofSwfUrl: "http://www.nitrome.com/games/mutiny/mutiny.swf"
        });
        setMuted(muted);

        // Wait briefly for Frame 0 bridge + Frame 9 class linkage to initialize, then sync initial presets
        for (let i = 0; i < 60; i++) {
            await new Promise(r => setTimeout(r, 30));
            try {
                const st = callBridge("getState", "");
                if (host.bridgeReady && st && st.frame >= 19) break;
            } catch {}
        }
        if (initialMode === "god" || query.get("god") === "1") {
            callBridge("setGod", "1");
        }
        if (query.get("infHP") === "1") callBridge("setInfHP", "1");
        if (query.get("infAmmo") === "1") callBridge("setInfAmmo", "1");
        if (query.get("unlockAll") === "1") callBridge("setAllLevels", "1");
        const startLevel = query.get("level");
        if (startLevel) await host.jumpTo(startLevel);

        player.focus();
        host.ready = true;
    } catch (error) {
        host.error = String(error);
        stage.textContent = "无法载入游戏 · " + host.error;
        stage.id = "error";
    }
});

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
    allowScriptAccess: false,
    allowNetworking: "none",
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
    const mode = query.get("mode") ?? "original";
    const host = window.mutinyHost = { mode, ready: false };

    try {
        if (!["original", "god"].includes(mode)) {
            throw Error("未知的游戏模式: " + mode);
        }
        const source = mode === "god" ? "./god.swf" : "./original.swf";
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

        Object.assign(host, {
            player,
            source,
            setMuted,
            mute() { return setMuted(!muted); },
            restart() { location.reload(); }
        });

        player.addEventListener("loadedmetadata", () => setMuted(muted), { once: true });
        setMuted(muted);
        await api.load({
            url: source,
            base: "./",
            spoofSwfUrl: "http://www.nitrome.com/games/mutiny/mutiny.swf"
        });
        setMuted(muted);
        player.focus();
        host.ready = true;
    } catch (error) {
        host.error = String(error);
        stage.textContent = "无法载入游戏 · " + host.error;
        stage.id = "error";
    }
});

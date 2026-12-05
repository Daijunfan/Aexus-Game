"use strict";

window.RufflePlayer = window.RufflePlayer || {};
window.RufflePlayer.config = {
    publicPath: "./player/", autoplay: "on", unmuteOverlay: "hidden",
    splashScreen: false, polyfills: false, allowScriptAccess: false,
    allowNetworking: "internal", openUrlMode: "deny", contextMenu: "off",
    letterbox: "on", quality: "high", backgroundColor: "#000000",
    preferredRenderer: "canvas", backgroundExecutionMode: window.hoboSilent ? "mainThread" : "none"
};

window.addEventListener("DOMContentLoaded", async () => {
    const stage = document.getElementById("stage");
    const query = new URLSearchParams(location.search);
    const edition = query.get("edition") ?? "hobo1";
    const mode = query.get("mode") ?? "original";
    const host = window.hoboHost = { edition, mode, ready: false };

    try {
        if (!/^hobo[1-7]$/.test(edition) || !["original", "god"].includes(mode)) {
            throw Error("未知的游戏版本或模式");
        }
        const source = edition === "hobo1" && mode === "original"
            ? "./original.swf" : "./editions/" + edition + "/" + mode + ".swf";
        const player = window.RufflePlayer.newest().createPlayer();
        player.tabIndex = 0;
        stage.appendChild(player);
        const api = player.ruffle();
        let muted = Boolean(window.hoboSilent || window.hoboStartMuted);
        function setMuted(value) {
            muted = Boolean(value || window.hoboSilent);
            api.volume = muted ? 0 : 1;
            return muted;
        }
        Object.assign(host, {
            player, source,
            key(key) {
                const upper = key.toUpperCase();
                const keyCode = upper.charCodeAt(0);
                const options = {key, code: "Key" + upper, keyCode, which: keyCode, bubbles: true, composed: true};
                player.focus();
                player.dispatchEvent(new KeyboardEvent("keydown", options));
                setTimeout(() => player.dispatchEvent(new KeyboardEvent("keyup", options)), 60);
            },
            setMuted,
            mute() { return setMuted(!muted); },
            restart() { location.reload(); }
        });
        player.addEventListener("loadedmetadata", () => setMuted(muted), {once: true});
        setMuted(muted);
        await api.load({url: source});
        setMuted(muted);
        player.focus();
        host.ready = true;
    } catch (error) {
        host.error = String(error);
        stage.textContent = "无法载入游戏 · " + host.error;
        stage.id = "error";
    }
});

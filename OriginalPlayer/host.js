"use strict";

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
    backgroundColor: "#08090c",
    preferredRenderer: "canvas",
    backgroundExecutionMode: window.marioSilent ? "mainThread" : "none"
};

(() => {
    const EDITIONS = new Set([
        "mario-combat", "mario-combat-deluxe", "super-smash-flash",
        "mario-remix-boss", "super-mario-rampage", "gangster-bros"
    ]);
    const stage = () => document.getElementById("stage");

    window.addEventListener("DOMContentLoaded", async () => {
        const root = stage();
        const params = new URLSearchParams(location.search);
        const edition = params.get("edition") || "mario-combat";
        const requestedMode = params.get("mode") || "original";
        const mode = requestedMode === "god" ? "invincible" : requestedMode;
        const host = window.marioHost = {
            edition, mode, source: "", ready: false, player: null,
            gamepad: [[], []], error: null,
            setMuted: () => false,
            restart: () => {},
            setPaused: () => false,
            setFocus: () => {}
        };

        try {
            if (!EDITIONS.has(edition) || !["original", "invincible"].includes(mode)) {
                throw new Error("Unknown game edition or play mode.");
            }

            const response = await fetch("./catalog.json", {cache: "no-store"});
            if (!response.ok) throw new Error("Unable to load the local game catalog.");
            const catalog = await response.json();
            if (catalog.schemaVersion !== 1 || !Array.isArray(catalog.games)) {
                throw new Error("The local game catalog has an unsupported format.");
            }
            const entry = catalog.games.find(item => item && item.id === edition);
            if (!entry) throw new Error("The selected game is not present in the local catalog.");

            const relativeSource = entry[mode];
            if (typeof relativeSource !== "string" ||
                !relativeSource.startsWith("games/" + edition + "/") ||
                !relativeSource.endsWith(".swf") || relativeSource.includes("..")) {
                throw new Error("The selected movie path is invalid.");
            }
            host.source = "./" + relativeSource;
            host.gamepad = [
                Array.isArray(entry.gamepad) ? entry.gamepad.slice(0, 12) : [],
                Array.isArray(entry.gamepadP2) ? entry.gamepadP2.slice(0, 12) : []
            ];

            const player = window.RufflePlayer.newest().createPlayer();
            player.tabIndex = 0;
            root.appendChild(player);
            const api = player.ruffle();
            const requestedMute = () => Boolean(window.marioSilent || (typeof window.marioDesiredMuted === "boolean" ? window.marioDesiredMuted : window.marioStartMuted));
            let muted = requestedMute();
            let userPaused = Boolean(window.marioDesiredPaused);
            let focused = window.marioSilent === true || document.hasFocus();
            let playbackPaused = null;

            function setMuted(value) {
                muted = Boolean(value || window.marioSilent);
                window.marioDesiredMuted = muted;
                api.volume = muted ? 0 : 1;
                return muted;
            }
            function syncPlaybackState() {
                const shouldPause = userPaused || !focused;
                if (playbackPaused === shouldPause) return;
                playbackPaused = shouldPause;
                if (shouldPause) api.suspend();
                else api.resume();
            }
            function setPaused(value) {
                userPaused = Boolean(value);
                window.marioDesiredPaused = userPaused;
                syncPlaybackState();
                return userPaused;
            }
            function setFocus(value) {
                focused = Boolean(value);
                syncPlaybackState();
                return focused;
            }

            Object.assign(host, {
                player,
                setMuted,
                restart() { location.reload(); },
                setPaused,
                setFocus
            });

            player.addEventListener("loadedmetadata", () => setMuted(requestedMute()), {once: true});
            setMuted(requestedMute());
            await api.load({url: host.source});
            root.querySelector("#loading")?.remove();
            setMuted(requestedMute());
            host.ready = true;
            syncPlaybackState();
            player.focus({preventScroll: true});
            window.dispatchEvent(new CustomEvent("mariohostready", {detail: {edition, mode}}));
        } catch (error) {
            host.error = String(error && error.message ? error.message : error);
            root.classList.add("error");
            root.textContent = "Unable to load this game.\n" + host.error;
            window.dispatchEvent(new CustomEvent("mariohosterror", {detail: host.error}));
        }
    });
})();

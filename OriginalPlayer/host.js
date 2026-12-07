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
    contextMenu: "off",
    scale: "showAll",
    forceScale: true,
    letterbox: "on",
    quality: "high",
    backgroundColor: "#000000",
    preferredRenderer: "webgl",
    backgroundExecutionMode: window.deSilent ? "mainThread" : "none"
};

function parseBridgeState(raw) {
    if (typeof raw !== "string" || !raw.includes("|")) return null;
    const p = raw.split("|");
    if (p.length < 18) return null;
    return {
        raw,
        frameLabel: p[0] || "",
        currentFrame: Number(p[1]) || 0,
        selectedLevel: Number(p[2]) || 1,
        startPlayers: Number(p[3]) || 1,
        paused: p[4] === "1",
        infHealth: p[5] === "1",
        infWeapon: p[6] === "1",
        oneHitKill: p[7] === "1",
        allUnlocked: p[8] === "1",
        p1HP: Number(p[9]),
        p2HP: Number(p[10]),
        p1Weapon: Number(p[11]),
        p2Weapon: Number(p[12]),
        baddiesAlive: Number(p[13]),
        talosHP: Number(p[14]),
        cyclopsHP: Number(p[15]),
        p1X: Number(p[16]),
        p2X: Number(p[17])
    };
}

window.addEventListener("DOMContentLoaded", async () => {
    const stage = document.getElementById("stage");
    const query = new URLSearchParams(location.search);
    const cheats = {
        infHealth: query.get("infHealth") === "1",
        infWeapon: query.get("infWeapon") === "1",
        oneHitKill: query.get("oneHitKill") === "1"
    };
    let wantAllUnlocked = query.get("unlockAll") === "1";
    const initialLevel = Number(query.get("level") || 0);
    const initialPlayers = Number(query.get("players") || 1) === 2 ? 2 : 1;

    const host = window.deHost = {
        source: "./original.swf",
        ready: false,
        bridgeReady: false,
        cheats
    };

    try {
        const player = window.RufflePlayer.newest().createPlayer();
        player.tabIndex = 0;
        stage.appendChild(player);
        const api = player.ruffle();
        let muted = Boolean(window.deSilent || window.deStartMuted);

        function setMuted(value) {
            muted = Boolean(value || window.deSilent);
            api.volume = muted ? 0 : 1;
            return muted;
        }

        function invokeBridge(cmd, a1 = "", a2 = "") {
            try {
                let res = null;
                if (typeof player.deBridge === "function") {
                    res = player.deBridge(String(cmd), String(a1), String(a2));
                } else if (typeof api.callExternalInterface === "function") {
                    res = api.callExternalInterface("deBridge", String(cmd), String(a1), String(a2));
                }
                if (typeof res === "string" && res.includes("|")) {
                    host.bridgeReady = true;
                    return parseBridgeState(res);
                }
            } catch (_) {}
            return null;
        }

        function syncCheatsToBridge() {
            const spec = [cheats.infHealth ? "1" : "0", cheats.infWeapon ? "1" : "0", cheats.oneHitKill ? "1" : "0"].join(",");
            return invokeBridge("setCheats", spec);
        }

        Object.assign(host, {
            player,
            setMuted,
            mute() { return setMuted(!muted); },
            restart() { location.reload(); },
            getState() { return invokeBridge("getState"); },
            setCheats(next) {
                if (typeof next.infHealth === "boolean") cheats.infHealth = next.infHealth;
                if (typeof next.infWeapon === "boolean") cheats.infWeapon = next.infWeapon;
                if (typeof next.oneHitKill === "boolean") cheats.oneHitKill = next.oneHitKill;
                const state = syncCheatsToBridge();
                window.webkit?.messageHandlers?.deBridgeState?.postMessage(state || cheats);
                return state;
            },
            toggleCheat(key) {
                if (!(key in cheats)) return host.getState();
                cheats[key] = !cheats[key];
                return host.setCheats({});
            },
            unlockAllLevels() {
                wantAllUnlocked = true;
                return invokeBridge("unlockAllLevels");
            },
            jumpToLevel(level, players = 1) {
                return invokeBridge("jumpToLevel", Number(level), Number(players) === 2 ? 2 : 1);
            },
            togglePause() {
                return invokeBridge("togglePause");
            },
            skipToTitle() {
                return invokeBridge("skipToTitle");
            },
            gotoLevelSelect() {
                wantAllUnlocked = true;
                return invokeBridge("gotoLevelSelect");
            },
            warpToBoss() {
                return invokeBridge("warpToBoss");
            }
        });

        player.addEventListener("loadedmetadata", () => setMuted(muted), { once: true });
        setMuted(muted);
        await api.load({
            url: host.source,
            spoofSwfUrl: "http://www.nitrome.com/games/doubleedged/doubleedged.swf",
            base: "http://www.nitrome.com/games/doubleedged/",
            scale: "showAll",
            forceScale: true,
            letterbox: "on"
        });
        setMuted(muted);
        player.focus({ preventScroll: true });
        host.ready = true;

        // Wait until Frame 1 eager DEBridge registers ExternalInterface callback, then sync initial flags!
        let attempts = 0;
        let jumpedInitial = false;
        const bootSync = setInterval(() => {
            attempts += 1;
            const st = syncCheatsToBridge();
            if (st) {
                if (wantAllUnlocked) invokeBridge("unlockAllLevels");
                if (initialLevel >= 1 && initialLevel <= 12 && !jumpedInitial && st.currentFrame >= 20) {
                    jumpedInitial = true;
                    invokeBridge("jumpToLevel", initialLevel, initialPlayers);
                }
                if (!initialLevel || jumpedInitial) {
                    clearInterval(bootSync);
                }
            } else if (attempts > 120) {
                clearInterval(bootSync);
            }
        }, 50);
    } catch (error) {
        host.error = String(error);
        stage.textContent = "无法载入《双刃战士》原版资源 · " + host.error;
        stage.id = "error";
    }
});

(() => {
    "use strict";

    // Standard 12-bit dual-gamepad mask matching OriginalGameView.sampleController:
    // bit 0: Left, 1: Right, 2: Up, 3: Down, 4: Primary(A/Fire), 5: Secondary(B),
    // bit 6: Start/Pause(Menu), 7: Select(Options/Confirm),
    // bit 8: L1, 9: R1, 10: R2, 11: L2
    const PROFILES = {
        default: [
            // P1: Arrow keys + Space / J / P / Enter
            [
                ["ArrowLeft", "ArrowLeft", 37], ["ArrowRight", "ArrowRight", 39],
                ["ArrowUp", "ArrowUp", 38], ["ArrowDown", "ArrowDown", 40],
                [" ", "Space", 32], ["j", "KeyJ", 74],
                ["p", "KeyP", 80], ["Enter", "Enter", 13],
                ["q", "KeyQ", 81], ["e", "KeyE", 69],
                ["z", "KeyZ", 90], ["x", "KeyX", 88]
            ],
            // P2: WASD + F / G / Shift / Tab
            [
                ["a", "KeyA", 65], ["d", "KeyD", 68],
                ["w", "KeyW", 87], ["s", "KeyS", 83],
                ["f", "KeyF", 70], ["g", "KeyG", 71],
                ["Escape", "Escape", 27], ["Shift", "ShiftRight", 16],
                ["r", "KeyR", 82], ["t", "KeyT", 84],
                ["c", "KeyC", 67], ["v", "KeyV", 86]
            ]
        ],
        wasd_arrows: [
            // P1: WASD + Space / Q (for dual-player maze games like Tank Trouble)
            [
                ["a", "KeyA", 65], ["d", "KeyD", 68],
                ["w", "KeyW", 87], ["s", "KeyS", 83],
                ["q", "KeyQ", 81], [" ", "Space", 32],
                ["p", "KeyP", 80], ["Enter", "Enter", 13],
                ["e", "KeyE", 69], ["r", "KeyR", 82],
                ["f", "KeyF", 70], ["g", "KeyG", 71]
            ],
            // P2: Arrow keys + M / Enter
            [
                ["ArrowLeft", "ArrowLeft", 37], ["ArrowRight", "ArrowRight", 39],
                ["ArrowUp", "ArrowUp", 38], ["ArrowDown", "ArrowDown", 40],
                ["m", "KeyM", 77], ["Enter", "Enter", 13],
                ["Escape", "Escape", 27], ["Shift", "ShiftRight", 16],
                ["k", "KeyK", 75], ["l", "KeyL", 76],
                [",", "Comma", 188], [".", "Period", 190]
            ]
        ],
        nes_keyboard_fallback: [
            // P1 NES fallback: WASD + J/K + Enter/Shift
            [
                ["a", "KeyA", 65], ["d", "KeyD", 68],
                ["w", "KeyW", 87], ["s", "KeyS", 83],
                ["j", "KeyJ", 74], ["k", "KeyK", 75],
                ["Enter", "Enter", 13], ["Shift", "ShiftLeft", 16],
                ["q", "KeyQ", 81], ["e", "KeyE", 69],
                [" ", "Space", 32], ["z", "KeyZ", 90]
            ],
            // P2 NES fallback: Arrows + Numpad/M/N + RightShift
            [
                ["ArrowLeft", "ArrowLeft", 37], ["ArrowRight", "ArrowRight", 39],
                ["ArrowUp", "ArrowUp", 38], ["ArrowDown", "ArrowDown", 40],
                ["m", "KeyM", 77], ["n", "KeyN", 78],
                ["/", "Slash", 191], ["Shift", "ShiftRight", 16],
                [",", "Comma", 188], [".", "Period", 190],
                ["'", "Quote", 222], [";", "Semicolon", 186]
            ]
        ]
    };

    const PREVENT_SCROLL_CODES = new Set([
        "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Space", "Tab"
    ]);

    const heldMasks = [0, 0];
    const activeKeys = new Map();
    let currentProfile = "default";
    let suspendedByWindow = false;

    function resolveTarget() {
        const host = window.tankHost;
        if (!host) return null;
        if (host.runtime === "nes") {
            return host.getCanvas?.() || document.getElementById("nes-canvas") || window;
        }
        return host.player || document.querySelector("ruffle-player") || null;
    }

    function dispatchSyntheticKey(target, type, binding) {
        if (!target) return;
        const [key, code, keyCode] = binding;
        target.dispatchEvent(new KeyboardEvent(type, {
            key,
            code,
            keyCode,
            which: keyCode,
            bubbles: true,
            composed: true,
            cancelable: true
        }));
    }

    function setKeyProfile(name) {
        if (PROFILES[name]) {
            releaseControllers();
            currentProfile = name;
        }
    }

    function applyMaskToKeyboard(playerIndex, mask) {
        const idx = playerIndex === 1 ? 1 : 0;
        const host = window.tankHost;
        const target = resolveTarget();
        if (!target || !host?.ready) return;

        const profileName = host.runtime === "nes" ? "nes_keyboard_fallback" : currentProfile;
        const bindings = PROFILES[profileName][idx];
        const prev = heldMasks[idx];

        if (mask && !prev && typeof target.focus === "function") {
            target.focus({ preventScroll: true });
        }
        for (let bitIndex = 0; bitIndex < bindings.length; bitIndex++) {
            const bit = 1 << bitIndex;
            if ((prev ^ mask) & bit) {
                dispatchSyntheticKey(target, (mask & bit) ? "keydown" : "keyup", bindings[bitIndex]);
            }
        }
        heldMasks[idx] = mask;
    }

    function setController(playerIndexOrMask, maybeMask) {
        let playerIndex = 0;
        let mask = 0;
        if (typeof maybeMask === "undefined") {
            mask = Number(playerIndexOrMask) || 0;
        } else {
            playerIndex = playerIndexOrMask === 1 ? 1 : 0;
            mask = Number(maybeMask) || 0;
        }

        const host = window.tankHost;
        if (!host || !host.ready) return;

        // For NES runtime, delegate directly to JSNES controller bridge when available.
        if (host.runtime === "nes") {
            if (typeof host.setController === "function") {
                heldMasks[playerIndex] = mask;
                host.setController(playerIndex, mask);
                return;
            }
            const activeNes = window.tankNesHost?.getActive?.();
            if (typeof activeNes?.setController === "function") {
                heldMasks[playerIndex] = mask;
                activeNes.setController(playerIndex, mask);
                return;
            }
        }

        applyMaskToKeyboard(playerIndex, mask);
    }

    function releaseControllers() {
        if (heldMasks[0] !== 0) setController(0, 0);
        if (heldMasks[1] !== 0) setController(1, 0);
    }

    function releaseKeyboard() {
        const target = resolveTarget();
        for (const binding of activeKeys.values()) {
            dispatchSyntheticKey(target, "keyup", binding);
        }
        activeKeys.clear();
    }

    function releaseAll() {
        releaseControllers();
        releaseKeyboard();
    }

    // Track physical keyboard presses for clean zero-ghost-key release on blur/focus loss
    // and prevent browser page scroll / tab focus escape during 1P/2P/3P play.
    window.addEventListener("keydown", event => {
        if (PREVENT_SCROLL_CODES.has(event.code) && !event.metaKey && !event.ctrlKey) {
            event.preventDefault();
        }
        if (event.isTrusted) {
            activeKeys.set(event.code, [event.key, event.code, event.keyCode]);
        }
    }, true);

    window.addEventListener("keyup", event => {
        if (event.isTrusted) {
            activeKeys.delete(event.code);
        }
    }, true);

    window.addEventListener("blur", () => {
        releaseAll();
    });

    function setFocus(focused) {
        const host = window.tankHost;
        if (!host || !host.ready) return;

        if (typeof host.setFocus === "function") {
            if (!focused) releaseAll();
            host.setFocus(Boolean(focused));
            return;
        }

        if (focused) {
            if (suspendedByWindow) {
                if (typeof host.setPaused === "function") {
                    host.setPaused(false);
                } else if (host.runtime === "swf" && host.player?.ruffle) {
                    host.player.ruffle().resume();
                }
                suspendedByWindow = false;
            }
            const target = resolveTarget();
            if (target && typeof target.focus === "function") {
                target.focus({ preventScroll: true });
            }
        } else {
            releaseAll();
            if (typeof host.setPaused === "function") {
                suspendedByWindow = true;
                host.setPaused(true);
            } else if (host.runtime === "swf" && host.player?.ruffle) {
                const api = host.player.ruffle();
                if (api.isPlaying) {
                    suspendedByWindow = true;
                    api.suspend();
                }
            }
        }
    }

    window.tankInput = {
        setController,
        setFocus,
        setKeyProfile,
        releaseAll
    };
})();

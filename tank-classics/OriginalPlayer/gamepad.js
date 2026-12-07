(() => {
    "use strict";

    // Controller mask matching OriginalGameView.sampleControllers:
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
        tank_trouble: [
            [["s", "KeyS", 83], ["f", "KeyF", 70], ["e", "KeyE", 69], ["d", "KeyD", 68], ["q", "KeyQ", 81]],
            [["ArrowLeft", "ArrowLeft", 37], ["ArrowRight", "ArrowRight", 39], ["ArrowUp", "ArrowUp", 38],
                ["ArrowDown", "ArrowDown", 40], ["m", "KeyM", 77]]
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

    const arrows = PROFILES.default[0].slice(0, 4);
    const wasd = PROFILES.default[1].slice(0, 4);
    const key = c => [c.toLowerCase(), "Key" + c, c.charCodeAt(0)];
    PROFILES.wasd = [[...wasd, [" ", "Space", 32], [" ", "Space", 32], key("P")]];
    PROFILES.super_tank = [[...arrows, key("A"), key("S")]];
    PROFILES.arrows = [[...arrows, [" ", "Space", 32], key("A"), key("P")]];
    const hotseat = [...arrows, [" ", "Space", 32], key("W"), ["Enter", "Enter", 13], key("Q"),
        ["PageDown", "PageDown", 34], ["PageUp", "PageUp", 33]];
    PROFILES.hotseat = [hotseat, hotseat];
    const mouseAim = new Set(["awesome-tanks-2", "bubble-tanks-1", "bubble-tanks-2",
        "bubble-tanks-arenas", "maze-wii-tanks", "ballistics-power-tank", "bonus-m10-bubble-tanks-td"]);
    const PREVENT_SCROLL_CODES = new Set([
        "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Space", "Tab"
    ]);

    const heldMasks = [0, 0, 0];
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
        const idx = playerIndex;
        const host = window.tankHost;
        const target = resolveTarget();
        if (!target || !host?.ready) return;

        const profileName = host.runtime === "nes" ? "nes_keyboard_fallback" : currentProfile;
        const bindings = PROFILES[profileName][idx];
        if (!bindings) return;
        const prev = heldMasks[idx];

        if (mask && !prev && typeof target.focus === "function") {
            target.focus({ preventScroll: true });
        }
        const owns = code => PROFILES[profileName].some((row,p) =>
            row.some((binding,b) => binding[1] === code && Boolean(heldMasks[p] & (1 << b))));
        const changed = new Map();
        for (let i=0; i<bindings.length; i++) {
            if ((prev ^ mask) & (1 << i)) {
                const binding = bindings[i];
                changed.set(binding[1], {binding, wasHeld:owns(binding[1])});
            }
        }
        heldMasks[idx] = mask;
        for (const [code, {binding,wasHeld}] of changed) {
            const down = owns(code);
            if (down !== wasHeld && !activeKeys.has(code)) {
                dispatchSyntheticKey(target, down ? "keydown" : "keyup",binding);
            }
        }
    }

    function setController(playerIndexOrMask, maybeMask) {
        let playerIndex = 0;
        let mask = 0;
        if (typeof maybeMask === "undefined") {
            mask = Number(playerIndexOrMask) || 0;
        } else {
            playerIndex = Number(playerIndexOrMask);
            if (![0, 1, 2].includes(playerIndex)) return;
            mask = Number(maybeMask) || 0;
        }

        const host = window.tankHost;
        if (!host || !host.ready) return;

        if (host.runtime === "swf" && playerIndex === 2) {
            if (currentProfile === "tank_trouble") movePointer(mask, true);
            heldMasks[2] = mask;
            return;
        }
        if (playerIndex === 2) return;
        if (host.runtime === "swf" && !["tank_trouble","hotseat"].includes(currentProfile) && playerIndex === 1) return;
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

        if (playerIndex === 0 && mouseAim.has(host.game)) {
            const cursor = (mask >> 12) & 15;
            const direction = host.game === "bonus-m10-bubble-tanks-td" ? (mask & 15) | cursor : cursor;
            movePointer(direction | (mask & 16), true);
            mask &= ~16;
        }
        applyMaskToKeyboard(playerIndex, mask);
    }

    let pointerX = 0.5, pointerY = 0.5, pointerDown = false, pointerMask = 0, pointerFrame = 0;
    function movePointer(mask, start) {
        pointerMask = mask;
        const canvas = window.tankHost?.getCanvas?.();
        if (!canvas) return;
        const r = canvas.getBoundingClientRect();
        pointerX = Math.max(0.02, Math.min(0.98, pointerX + ((mask & 2 ? 1 : 0) - (mask & 1 ? 1 : 0)) * 0.012));
        pointerY = Math.max(0.02, Math.min(0.98, pointerY + ((mask & 8 ? 1 : 0) - (mask & 4 ? 1 : 0)) * 0.012));
        const down = Boolean(mask & 16);
        const options = {bubbles:true, composed:true, pointerType:"mouse", pointerId:1, isPrimary:true,
            clientX:r.left + r.width*pointerX, clientY:r.top + r.height*pointerY,
            button:down !== pointerDown ? 0 : -1, buttons:down ? 1 : 0};
        canvas.dispatchEvent(new PointerEvent("pointermove",options));
        if (down !== pointerDown) canvas.dispatchEvent(new PointerEvent(down ? "pointerdown" : "pointerup",options));
        pointerDown = down;
        if (start && pointerFrame) cancelAnimationFrame(pointerFrame);
        pointerFrame = mask & 15 ? requestAnimationFrame(() => movePointer(pointerMask, false)) : 0;
    }

    function releaseControllers() {
        if (heldMasks[0] !== 0 || pointerDown || pointerMask) setController(0, 0);
        if (heldMasks[1] !== 0) setController(1, 0);
        if (heldMasks[2] !== 0) setController(2, 0);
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
            if (window.tankHost?.runtime === "swf" && PROFILES[currentProfile].some((row,p) =>
                row.some((binding,b) => (heldMasks[p] & (1 << b)) && binding[1] === event.code))) {
                event.stopImmediatePropagation();
            }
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

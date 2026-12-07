"use strict";
(() => {
    // Authentic Nitrome Mutiny (2008) keyboard controls: camera panning via Arrow keys / WASD.
    const buttons = [
        ["ArrowLeft", "ArrowLeft", 37],
        ["ArrowRight", "ArrowRight", 39],
        ["ArrowUp", "ArrowUp", 38],
        ["ArrowDown", "ArrowDown", 40]
    ];
    let held = 0;
    let suspendedByApp = false;
    const keyboard = new Map();

    function send(target, type, binding) {
        const [key, code, keyCode] = binding;
        target.dispatchEvent(new KeyboardEvent(type, {
            key, code, keyCode, which: keyCode, bubbles: true, composed: true, cancelable: true
        }));
    }

    function setController(mask) {
        const target = window.mutinyHost?.player;
        if (!target || !window.mutinyHost.ready) return;
        if (mask && !held) target.focus({ preventScroll: true });
        buttons.forEach((binding, index) => {
            const bit = 1 << index;
            if ((held ^ mask) & bit) {
                send(target, mask & bit ? "keydown" : "keyup", binding);
            }
        });
        held = mask;
    }

    window.addEventListener("keydown", event => {
        if (event.isTrusted) keyboard.set(event.code, [event.key, event.code, event.keyCode]);
    }, true);
    window.addEventListener("keyup", event => {
        if (event.isTrusted) keyboard.delete(event.code);
    }, true);

    function releaseHeldInputs(target) {
        setController(0);
        for (const binding of keyboard.values()) send(target, "keyup", binding);
        keyboard.clear();
    }

    // Window focus changes NEVER suspend Ruffle so auxiliary panels (15-Weapon Guide) run at 0 freeze!
    function setFocus(focused) {
        const target = window.mutinyHost?.player;
        if (!target || !window.mutinyHost.ready) return;
        if (focused) {
            if (suspendedByApp) {
                target.ruffle().resume();
                suspendedByApp = false;
            }
            target.focus({ preventScroll: true });
        } else {
            releaseHeldInputs(target);
        }
    }

    function setSuspended(suspended) {
        const target = window.mutinyHost?.player;
        if (!target || !window.mutinyHost.ready) return;
        const api = target.ruffle();
        if (suspended) {
            releaseHeldInputs(target);
            if (api.isPlaying) {
                suspendedByApp = true;
                api.suspend();
            }
        } else if (suspendedByApp) {
            suspendedByApp = false;
            api.resume();
        }
    }

    window.mutinyInput = { setController, setFocus, setSuspended };
})();

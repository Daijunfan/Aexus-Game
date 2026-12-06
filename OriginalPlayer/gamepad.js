"use strict";
(() => {
    const buttons = [
        ["ArrowLeft", "ArrowLeft", 37],
        ["ArrowRight", "ArrowRight", 39],
        ["ArrowUp", "ArrowUp", 38],
        ["ArrowDown", "ArrowDown", 40],
        [" ", "Space", 32],
        ["Enter", "Enter", 13],
        ["Escape", "Escape", 27],
        ["p", "KeyP", 80]
    ];
    let held = 0;
    let suspendedByWindow = false;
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

    function setFocus(focused) {
        const target = window.mutinyHost?.player;
        if (!target || !window.mutinyHost.ready) return;
        const api = target.ruffle();
        if (focused) {
            if (suspendedByWindow) api.resume();
            suspendedByWindow = false;
            target.focus({ preventScroll: true });
        } else {
            setController(0);
            for (const binding of keyboard.values()) send(target, "keyup", binding);
            keyboard.clear();
            if (api.isPlaying) {
                suspendedByWindow = true;
                api.suspend();
            }
        }
    }

    window.mutinyInput = { setController, setFocus };
})();

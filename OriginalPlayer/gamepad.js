"use strict";
(() => {
    // Bit order matches OriginalGameView.sampleController. Flash receives ordinary held keys.
    const buttons = [
        ["ArrowLeft", "ArrowLeft", 37], ["ArrowRight", "ArrowRight", 39],
        ["ArrowUp", "ArrowUp", 38], ["ArrowDown", "ArrowDown", 40],
        ["a", "KeyA", 65], ["s", "KeyS", 83], ["p", "KeyP", 80],
        ["Enter", "Enter", 13], ["Shift", "ShiftLeft", 16], ["Tab", "Tab", 9],
        ["d", "KeyD", 68], ["w", "KeyW", 87]
    ];
    let held = 0;
    let suspendedByWindow = false;
    const keyboard = new Map();

    function send(target, type, binding, shiftKey) {
        const [key, code, keyCode] = binding;
        target.dispatchEvent(new KeyboardEvent(type, {
            key, code, keyCode, which: keyCode, shiftKey, bubbles: true, composed: true, cancelable: true
        }));
    }

    function setController(mask) {
        const target = window.hoboHost?.player;
        if (!target || !window.hoboHost.ready) return;
        if (mask && !held) target.focus({preventScroll: true});
        buttons.forEach((binding, index) => {
            const bit = 1 << index;
            if ((held ^ mask) & bit) send(target, mask & bit ? "keydown" : "keyup", binding, !!(mask & (1 << 8)));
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
        const target = window.hoboHost?.player;
        if (!target || !window.hoboHost.ready) return;
        const api = target.ruffle();
        if (focused) {
            if (suspendedByWindow) api.resume();
            suspendedByWindow = false;
            target.focus({preventScroll: true});
        } else {
            setController(0);
            for (const binding of keyboard.values()) send(target, "keyup", binding, false);
            keyboard.clear();
            if (api.isPlaying) {
                suspendedByWindow = true;
                api.suspend();
            }
        }
    }
    window.hoboInput = {setController, setFocus};
})();

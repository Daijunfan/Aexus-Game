"use strict";
(() => {
    const BIT_COUNT = 12;
    const held = [0, 0];
    const pending = [0, 0];
    const mouseHeld = [false, false];
    const cursors = [null, null];
    const pendingMotion = [[0, 0], [0, 0]];
    const indicators = [null, null];
    const keyboard = new Map();
    let desiredFocus = window.marioSilent === true || document.hasFocus();

    function keyDetails(value) {
        if (typeof value !== "string" || !value) return null;
        const known = {
            ArrowLeft: ["ArrowLeft", "ArrowLeft", 37],
            ArrowRight: ["ArrowRight", "ArrowRight", 39],
            ArrowUp: ["ArrowUp", "ArrowUp", 38],
            ArrowDown: ["ArrowDown", "ArrowDown", 40],
            Enter: ["Enter", "Enter", 13],
            Backspace: ["Backspace", "Backspace", 8],
            Escape: ["Escape", "Escape", 27],
            Space: [" ", "Space", 32],
            Shift: ["Shift", "ShiftLeft", 16],
            Tab: ["Tab", "Tab", 9]
        };
        if (known[value]) return known[value];
        if (/^Key[A-Z]$/.test(value)) return [value.slice(3).toLowerCase(), value, value.charCodeAt(3)];
        if (/^Digit[0-9]$/.test(value)) return [value.slice(5), value, value.charCodeAt(5)];
        if (/^[a-zA-Z]$/.test(value)) {
            const upper = value.toUpperCase();
            return [value, "Key" + upper, upper.charCodeAt(0)];
        }
        return null;
    }

    function send(target, type, details, shiftKey) {
        const [key, code, keyCode] = details;
        target.dispatchEvent(new KeyboardEvent(type, {
            key, code, keyCode, which: keyCode, shiftKey,
            bubbles: true, composed: true, cancelable: true
        }));
    }

    function pointerTarget(player) {
        return player.shadowRoot?.querySelector("canvas") || player;
    }

    function ensureCursor(index, target) {
        const rect = target.getBoundingClientRect();
        if (!cursors[index]) cursors[index] = {x: rect.width / 2, y: rect.height / 2};
        cursors[index].x = Math.max(0, Math.min(rect.width, cursors[index].x));
        cursors[index].y = Math.max(0, Math.min(rect.height, cursors[index].y));
        return {rect, point: cursors[index]};
    }

    function indicator(index) {
        if (indicators[index]) return indicators[index];
        const element = document.createElement("div");
        element.setAttribute("aria-hidden", "true");
        element.style.cssText = [
            "position:fixed", "width:18px", "height:18px", "box-sizing:border-box",
            "border:1px solid #fff", "border-radius:50%", "box-shadow:0 0 0 1px #b21e2b",
            "pointer-events:none", "z-index:2147483647", "display:none",
            "transform:translate(-50%,-50%)"
        ].join(";");
        document.body.appendChild(element);
        indicators[index] = element;
        return element;
    }

    function hideAim(index) {
        if (index === undefined) {
            for (const element of indicators) if (element) element.style.display = "none";
        } else if (indicators[index]) {
            indicators[index].style.display = "none";
        }
    }

    function dispatchPointer(index, kind) {
        const host = window.marioHost;
        const player = host && host.player;
        if (!player || !host.ready) return;
        const target = pointerTarget(player);
        const {rect, point} = ensureCursor(index, target);
        const clientX = rect.left + point.x;
        const clientY = rect.top + point.y;
        const buttons = mouseHeld[index] ? 1 : 0;
        const pointerOptions = {
            bubbles: true, composed: true, cancelable: true,
            pointerId: index + 11, pointerType: "mouse", isPrimary: index === 0,
            clientX, clientY, screenX: clientX, screenY: clientY,
            button: kind === "pointermove" ? -1 : 0, buttons
        };
        if (typeof PointerEvent === "function") {
            target.dispatchEvent(new PointerEvent(kind, pointerOptions));
        }
        const mouseKind = kind === "pointermove" ? "mousemove"
            : kind === "pointerdown" ? "mousedown" : "mouseup";
        target.dispatchEvent(new MouseEvent(mouseKind, {
            bubbles: true, composed: true, cancelable: true,
            clientX, clientY, screenX: clientX, screenY: clientY,
            button: mouseKind === "mousemove" ? -1 : 0,
            buttons
        }));
        if (kind === "pointermove") {
            const aim = indicator(index);
            aim.style.left = clientX + "px";
            aim.style.top = clientY + "px";
            aim.style.display = "block";
        }
    }

    function setMouseButton(index, down) {
        const next = Boolean(down);
        if (mouseHeld[index] === next) return;
        mouseHeld[index] = next;
        dispatchPointer(index, next ? "pointerdown" : "pointerup");
    }

    function movePointer(dx, dy, playerIndex = 0) {
        const index = playerIndex === 1 ? 1 : 0;
        const deltaX = Number(dx);
        const deltaY = Number(dy);
        if (!desiredFocus) return null;
        if (!Number.isFinite(deltaX) || !Number.isFinite(deltaY)) return null;
        const host = window.marioHost;
        if (!host || !host.ready || !host.player) {
            pendingMotion[index][0] = Math.max(-4000, Math.min(4000, pendingMotion[index][0] + deltaX));
            pendingMotion[index][1] = Math.max(-4000, Math.min(4000, pendingMotion[index][1] + deltaY));
            return null;
        }
        if (deltaX === 0 && deltaY === 0) {
            hideAim(index);
            return cursors[index];
        }
        const target = pointerTarget(host.player);
        const {rect, point} = ensureCursor(index, target);
        if (rect.width <= 0 || rect.height <= 0) return null;
        point.x = Math.max(0, Math.min(rect.width, point.x + deltaX));
        point.y = Math.max(0, Math.min(rect.height, point.y + deltaY));
        dispatchPointer(index, "pointermove");
        return {x: point.x, y: point.y};
    }

    // One logical key can be bound to several buttons and both controllers.
    // Emit only aggregate transitions, including physical keyboard ownership.
    function controllerKeys() {
        const result = new Map();
        const mappings = window.marioHost?.gamepad || [];
        for (let index = 0; index < 2; index += 1) {
            for (let bit = 0; bit < BIT_COUNT; bit += 1) {
                if (!(held[index] & (1 << bit))) continue;
                const details = keyDetails((mappings[index] || [])[bit]);
                if (details) result.set(details[1], details);
            }
        }
        return result;
    }

    function setControllers(masks) {
        const next = [0,1].map(i => desiredFocus ? Number(masks[i]) & 8191 : 0);
        pending[0] = next[0]; pending[1] = next[1];
        const host = window.marioHost, target = host && host.player;
        if (!target || !host.ready) return;
        const before = controllerKeys();
        if ((next[0] && !held[0]) || (next[1] && !held[1])) target.focus({preventScroll: true});
        held[0] = next[0]; held[1] = next[1];
        const after = controllerKeys();
        for (const [code, details] of before) {
            if (!after.has(code) && !keyboard.has(code)) send(target, "keyup", details, false);
        }
        for (const [code, details] of after) {
            if (!before.has(code) && !keyboard.has(code)) send(target, "keydown", details, false);
        }
        for (let i = 0; i < 2; i++) {
            const mapping = host.gamepad[i] || [];
            setMouseButton(i, Boolean(next[i] & 4096) || mapping.some((binding, bit) =>
                binding === "MouseLeft" && (next[i] & (1 << bit)) !== 0));
        }
    }

    function setController(mask, playerIndex = 0) {
        const next = pending.slice(); next[playerIndex === 1 ? 1 : 0] = mask;
        setControllers(next);
    }

    function releaseAll() {
        const active = controllerKeys();
        for (const [code, details] of keyboard) active.set(code, details);
        held[0] = held[1] = pending[0] = pending[1] = 0;
        pendingMotion[0] = [0, 0];
        pendingMotion[1] = [0, 0];
        keyboard.clear();
        setMouseButton(0, false);
        setMouseButton(1, false);
        const target = window.marioHost && window.marioHost.player;
        if (target) for (const details of active.values()) send(target, "keyup", details, false);
        hideAim();
    }

    window.addEventListener("keydown", event => {
        if (!event.isTrusted) return;
        keyboard.set(event.code, [event.key, event.code, event.keyCode]);
        if (controllerKeys().has(event.code)) {
            event.preventDefault();
            event.stopImmediatePropagation();
        }
    }, true);
    window.addEventListener("keyup", event => {
        if (!event.isTrusted) return;
        keyboard.delete(event.code);
        if (controllerKeys().has(event.code)) {
            event.preventDefault();
            event.stopImmediatePropagation();
        }
    }, true);
    window.addEventListener("mousemove", event => {
        if (event.isTrusted) hideAim();
    }, true);

    function applyFocus(focused) {
        const host = window.marioHost;
        const target = host && host.player;
        if (!target || !host.ready) return;
        if (typeof host.setFocus === "function") host.setFocus(focused);
        if (focused) target.focus({preventScroll: true});
        else releaseAll();
    }

    function setFocus(focused) {
        desiredFocus = Boolean(focused);
        if (!desiredFocus) releaseAll();
        applyFocus(desiredFocus);
    }

    window.addEventListener("mariohostready", () => {
        if (!desiredFocus) { releaseAll(); applyFocus(false); return; }
        setControllers(pending.slice());
        for (let index = 0; index < 2; index += 1) {
            const dx = pendingMotion[index][0];
            const dy = pendingMotion[index][1];
            pendingMotion[index] = [0, 0];
            if (dx || dy) movePointer(dx, dy, index);

        }
        applyFocus(desiredFocus);
    });

    window.marioInput = {setFocus, setController, setControllers, movePointer, releaseAll};
})();

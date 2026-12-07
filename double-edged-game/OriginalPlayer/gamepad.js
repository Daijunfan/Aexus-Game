"use strict";
(() => {
    // Orthogonal, zero-overlap P1 & P2 bindings matching authentic 2009 Nitrome Double Edged:
    // P1: ArrowLeft(37), ArrowRight(39), ArrowUp(38), ArrowDown(40), Comma ,(188), Period .(190)
    // P2: KeyA(65), KeyD(68), KeyW(87), KeyS(83), KeyG(71), KeyH(72)
    // Global: Space(32) continue/resume, KeyP(80) live pause/resume toggle
    const P1_BINDINGS = [
        ["ArrowLeft", "ArrowLeft", 37],
        ["ArrowRight", "ArrowRight", 39],
        ["ArrowUp", "ArrowUp", 38],
        ["ArrowDown", "ArrowDown", 40],
        [",", "Comma", 188],
        [".", "Period", 190],
        [" ", "Space", 32]
    ];

    const P2_BINDINGS = [
        ["a", "KeyA", 65],
        ["d", "KeyD", 68],
        ["w", "KeyW", 87],
        ["s", "KeyS", 83],
        ["g", "KeyG", 71],
        ["h", "KeyH", 72]
    ];

    const CODE_TO_BINDING = new Map();
    for (const b of P1_BINDINGS) CODE_TO_BINDING.set(b[1], b);
    for (const b of P2_BINDINGS) CODE_TO_BINDING.set(b[1], b);

    const kbHeld = new Set();
    const padHeld = new Set();
    const dispatchedHeld = new Map();
    let lastP1Mask = 0;
    let lastP2Mask = 0;
    let lastPauseBit = 0;

    function dispatchKey(target, type, binding) {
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

    function reconcile() {
        const target = window.deHost?.player;
        if (!target || !window.deHost.ready) return;

        const desired = new Map();
        for (const code of kbHeld) {
            const b = CODE_TO_BINDING.get(code);
            if (b) desired.set(code, b);
        }
        for (const code of padHeld) {
            const b = CODE_TO_BINDING.get(code);
            if (b) desired.set(code, b);
        }

        for (const [code, binding] of Array.from(dispatchedHeld.entries())) {
            if (!desired.has(code)) {
                dispatchedHeld.delete(code);
                dispatchKey(target, "keyup", binding);
            }
        }
        for (const [code, binding] of desired.entries()) {
            if (!dispatchedHeld.has(code)) {
                dispatchedHeld.set(code, binding);
                dispatchKey(target, "keydown", binding);
            }
        }
    }

    // Capture-phase physical keyCode/code normalization:
    // Defeats Chinese/IME full-width punctuation (`，` `。`, keyCode 229) and guarantees N-key rollover
    // for simultaneous P1 + P2 local co-op without ghosting or stuck repeat events.
    window.addEventListener("keydown", event => {
        if (!event.isTrusted) return;
        if (event.metaKey || event.ctrlKey || event.altKey) return;

        if (event.code === "KeyP") {
            event.preventDefault();
            event.stopPropagation();
            if (!event.repeat) window.deHost?.togglePause?.();
            return;
        }

        const binding = CODE_TO_BINDING.get(event.code);
        if (!binding) return;
        event.preventDefault();
        event.stopPropagation();
        if (!kbHeld.has(event.code)) {
            kbHeld.add(event.code);
            reconcile();
        }
    }, true);

    window.addEventListener("keyup", event => {
        if (!event.isTrusted) return;
        if (kbHeld.delete(event.code)) {
            event.preventDefault();
            event.stopPropagation();
            reconcile();
        }
    }, true);

    // Bit layout for Controller 1 (p1Mask):
    // 0:Left, 1:Right, 2:Up, 3:Down, 4:Attack(,), 5:Jump(.), 6:Confirm(Space), 7:PauseEdge
    // Bit layout for Controller 2 (p2Mask):
    // 0:Left(A), 1:Right(D), 2:Up(W), 3:Down(S), 4:Attack(G), 5:Jump(H), 7:PauseEdge
    function setControllers(p1Mask, p2Mask = 0) {
        const target = window.deHost?.player;
        if (!target || !window.deHost.ready) return;
        if ((p1Mask || p2Mask) && !lastP1Mask && !lastP2Mask) {
            target.focus({ preventScroll: true });
        }
        const pauseBit = ((p1Mask | p2Mask) >> 7) & 1;
        if (pauseBit && !lastPauseBit) {
            window.deHost?.togglePause?.();
        }
        lastPauseBit = pauseBit;
        lastP1Mask = p1Mask;
        lastP2Mask = p2Mask;

        padHeld.clear();
        for (let i = 0; i < P1_BINDINGS.length; i++) {
            if (p1Mask & (1 << i)) padHeld.add(P1_BINDINGS[i][1]);
        }
        for (let i = 0; i < P2_BINDINGS.length; i++) {
            if (p2Mask & (1 << i)) padHeld.add(P2_BINDINGS[i][1]);
        }
        reconcile();
    }

    function setFocus(focused) {
        const target = window.deHost?.player;
        if (!target || !window.deHost.ready) return;
        if (focused) {
            target.focus({ preventScroll: true });
        } else {
            // Release held keys cleanly so Spartans never keep running when switching apps,
            // while NEVER suspending Ruffle when opening/scrolling the non-activating Move Guide NSPanel!
            kbHeld.clear();
            padHeld.clear();
            lastP1Mask = 0;
            lastP2Mask = 0;
            lastPauseBit = 0;
            reconcile();
        }
    }

    // Synthetic key helper for automated headless tests
    function setSyntheticHeld(codes) {
        kbHeld.clear();
        for (const code of codes) kbHeld.add(code);
        reconcile();
    }

    window.deInput = { setControllers, setFocus, setSyntheticHeld };
})();

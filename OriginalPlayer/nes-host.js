"use strict";

/**
 * Tank Classics — Offline JSNES Runtime Bridge & Real-Time RAM Cheat Engine (Track-A)
 *
 * Exposes `window.tankNesHost.mount(options)` for Track-G (`host.js`) and populates
 * the unified `window.tankHost` contract required by Swift (`OriginalGameView.swift`)
 * and headless verification (`scripts/verify_original/verify_all.cjs`).
 *
 * Strictly offline: loads ROM bytes from `tank-local://` (or relative URL) via fetch,
 * renders 256x240 NTSC frames at 60.0988 Hz with crisp nearest-neighbor scaling,
 * routes stereo PCM through Web Audio (intercepted by `audio-bridge.js` -> AVAudioEngine),
 * supports 1P/2P zero-ghosting keyboard + dual Bluetooth controllers, and enforces
 * per-frame RAM cheats in `god` mode.
 */
(() => {
    const NES_WIDTH = 256;
    const NES_HEIGHT = 240;
    const NES_FPS = 60.0988;
    const NES_FRAME_MS = 1000 / NES_FPS;
    const AUDIO_BUFFER_SIZE = 16384; // power of 2 ring buffer (~340ms @ 48kHz)
    const AUDIO_MASK = AUDIO_BUFFER_SIZE - 1;

    // Matches jsnes.Controller button constants (verified against OriginalPlayer/nes/jsnes.min.js)
    const BTN = {
        A: 0,
        B: 1,
        SELECT: 2,
        START: 3,
        UP: 4,
        DOWN: 5,
        LEFT: 6,
        RIGHT: 7
    };

    // Standard bitmask order matching OriginalGameView.swift / gamepad.js:
    // bit 0: Left, 1: Right, 2: Up, 3: Down, 4: A/Fire(X/A), 5: B/Alt(Y/B),
    // bit 6: Start(Menu), 7: Select(Options/A-confirm), 8: L1, 9: R1, 10: R2, 11: L2
    const MASK_TO_NES = [
        [0, BTN.LEFT],
        [1, BTN.RIGHT],
        [2, BTN.UP],
        [3, BTN.DOWN],
        [4, BTN.A],
        [5, BTN.B],
        [6, BTN.START],
        [7, BTN.SELECT], // Options -> Select (matches OriginalGameView.sampleControllers bit 7)
        [8, BTN.SELECT], // Left shoulder -> Select
        [9, BTN.START],  // Right shoulder -> Start
        [10, BTN.A],     // Right trigger -> Fire (A)
        [11, BTN.B]      // Left trigger -> Rapid/Alt (B)
    ];

    function parseHexOrInt(val) {
        if (typeof val === "number" && Number.isFinite(val)) return val | 0;
        if (typeof val === "string") {
            const trimmed = val.trim();
            if (/^0x[0-9a-f]+$/i.test(trimmed)) return parseInt(trimmed, 16);
            if (/^\d+$/.test(trimmed)) return parseInt(trimmed, 10);
        }
        return NaN;
    }

    function normalizeCheats(rawList) {
        if (!Array.isArray(rawList)) return [];
        const normalized = [];
        for (const item of rawList) {
            if (!item || typeof item !== "object") continue;
            const address = parseHexOrInt(item.address);
            const value = parseHexOrInt(item.value);
            if (!Number.isFinite(address) || address < 0 || address > 0xFFFF) continue;
            if (!Number.isFinite(value)) continue;
            let condition = null;
            if (item.condition && typeof item.condition === "object") {
                const cAddr = parseHexOrInt(item.condition.address);
                if (Number.isFinite(cAddr) && cAddr >= 0 && cAddr <= 0xFFFF) {
                    condition = {
                        address: cAddr,
                        equals: item.condition.equals !== undefined ? parseHexOrInt(item.condition.equals) : null,
                        notEquals: item.condition.notEquals !== undefined ? parseHexOrInt(item.condition.notEquals) : null,
                        min: item.condition.min !== undefined ? parseHexOrInt(item.condition.min) : null,
                        max: item.condition.max !== undefined ? parseHexOrInt(item.condition.max) : null
                    };
                }
            }
            normalized.push({
                address,
                value: value & 0xFF,
                label: typeof item.label === "string" ? item.label : `0x${address.toString(16).toUpperCase()}`,
                mode: typeof item.mode === "string" ? item.mode : "set",
                condition
            });
        }
        return normalized;
    }

    function bytesToBinaryString(bytes) {
        // Chunked conversion avoids call stack limits on large ROMs.
        const chunks = [];
        const chunkSize = 0x8000;
        for (let i = 0; i < bytes.length; i += chunkSize) {
            chunks.push(String.fromCharCode.apply(null, bytes.subarray(i, i + chunkSize)));
        }
        return chunks.join("");
    }

    function validateInesHeader(bytes) {
        if (!bytes || bytes.length < 16) {
            throw new Error("NES ROM 文件过小，缺少 16 字节 iNES 文件头");
        }
        if (bytes[0] !== 0x4E || bytes[1] !== 0x45 || bytes[2] !== 0x53 || bytes[3] !== 0x1A) {
            throw new Error("无效的 iNES 文件头（非 NES\\x1A 格式）");
        }
    }

    function readNesRam(nes, address) {
        if (!nes?.cpu?.mem) return 0;
        if (address < 0x2000) return nes.cpu.mem[address & 0x07FF] & 0xFF;
        return nes.cpu.mem[address & 0xFFFF] & 0xFF;
    }

    function writeNesRam(nes, address, value) {
        if (!nes?.cpu?.mem) return;
        const byteVal = value & 0xFF;
        if (address < 0x2000) {
            nes.cpu.mem[address & 0x07FF] = byteVal;
        } else {
            nes.cpu.write(address & 0xFFFF, byteVal);
        }
    }

    function evaluateCondition(nes, cond) {
        if (!cond) return true;
        const cur = readNesRam(nes, cond.address);
        if (cond.equals !== null && cur !== (cond.equals & 0xFF)) return false;
        if (cond.notEquals !== null && cur === (cond.notEquals & 0xFF)) return false;
        if (cond.min !== null && cur < cond.min) return false;
        if (cond.max !== null && cur > cond.max) return false;
        return true;
    }

    function applyCheats(nes, cheats) {
        let applied = 0;
        for (let i = 0; i < cheats.length; i++) {
            const c = cheats[i];
            if (!evaluateCondition(nes, c.condition)) continue;
            const cur = readNesRam(nes, c.address);
            if (c.mode === "ifNonZero") {
                if (cur > 0 && cur < c.value) {
                    writeNesRam(nes, c.address, c.value);
                    applied++;
                }
            } else if (c.mode === "min") {
                if (cur < c.value) {
                    writeNesRam(nes, c.address, c.value);
                    applied++;
                }
            } else if (c.mode === "max") {
                if (cur > c.value) {
                    writeNesRam(nes, c.address, c.value);
                    applied++;
                }
            } else {
                // Default "set": unconditionally lock RAM address to target value.
                writeNesRam(nes, c.address, c.value);
                applied++;
            }
        }
        return applied;
    }

    let activeSession = null;

    /**
     * Mounts a JSNES instance inside `stage` for the given catalog entry and mode.
     * @param {object} options
     * @param {HTMLElement} options.stage - Container element (#stage)
     * @param {object} options.entry - Catalog game entry (id, nesCheats, originalFile, etc.)
     * @param {string} options.mode - "original" | "god"
     * @param {string} options.source - Relative URL to the .nes ROM
     * @param {boolean} [options.muted] - Initial mute state
     * @param {boolean} [options.silent] - Headless silent diagnostic mode
     * @returns {Promise<object>} The mounted tankHost controller object
     */
    async function mount(options) {
        if (activeSession) {
            activeSession.destroy();
            activeSession = null;
        }

        const stage = options.stage || document.getElementById("stage");
        const entry = options.entry || {};
        const gameId = options.game || entry.id || "nes-game";
        const mode = options.mode === "god" ? "god" : "original";
        const source = options.source || options.romUrl || (entry.originalFile ? "./" + entry.originalFile.replace(/^\.\//, "") : "");
        const silent = Boolean(options.silent ?? window.tankSilent);
        let muted = Boolean(silent || (options.muted ?? options.startMuted ?? window.tankStartMuted));

        if (!window.jsnes || typeof window.jsnes.NES !== "function") {
            throw new Error("离线 JSNES 运行时未加载（缺少 ./nes/jsnes.min.js）");
        }
        if (!source) {
            throw new Error("未提供 NES ROM 路径");
        }

        // Fetch ROM bytes strictly from local bundle
        const response = await fetch(source);
        if (!response.ok) {
            throw new Error(`无法读取 NES ROM (${response.status}): ${source}`);
        }
        const romBytes = new Uint8Array(await response.arrayBuffer());
        validateInesHeader(romBytes);
        const romBinary = bytesToBinaryString(romBytes);

        // Prepare crisp pixel-art canvas
        stage.innerHTML = "";
        const canvas = document.createElement("canvas");
        canvas.id = "nes-canvas";
        canvas.width = NES_WIDTH;
        canvas.height = NES_HEIGHT;
        canvas.tabIndex = 0;
        canvas.style.cssText = [
            "display:block",
            "width:100%",
            "height:100%",
            "max-width:100%",
            "max-height:100%",
            "aspect-ratio:256/240",
            "object-fit:contain",
            "image-rendering:pixelated",
            "image-rendering:crisp-edges",
            "background:#000",
            "outline:none"
        ].join(";");
        stage.appendChild(canvas);

        const ctx = canvas.getContext("2d", { alpha: false });
        if (!ctx) {
            throw new Error("无法创建 2D Canvas 上下文");
        }
        ctx.imageSmoothingEnabled = false;
        const imageData = ctx.createImageData(NES_WIDTH, NES_HEIGHT);
        const fb32 = new Uint32Array(imageData.data.buffer);
        fb32.fill(0xFF000000);
        ctx.putImageData(imageData, 0, 0);

        // Stereo audio ring buffer -> Web Audio ScriptProcessor -> Gain -> destination (captured by audio-bridge.js)
        const leftRing = new Float32Array(AUDIO_BUFFER_SIZE);
        const rightRing = new Float32Array(AUDIO_BUFFER_SIZE);
        let audioWrite = 0;
        let audioRead = 0;
        let audioCtx = null;
        let scriptNode = null;
        let gainNode = null;
        let sampleRate = 48000;

        function ensureAudio() {
            if (silent || audioCtx) return;
            const Ctx = window.AudioContext || window.webkitAudioContext;
            if (!Ctx) return;
            try {
                audioCtx = new Ctx();
                sampleRate = audioCtx.sampleRate || 48000;
                if (nes && nes.papu && typeof nes.papu.setSampleRate === "function") {
                    nes.papu.setSampleRate(sampleRate, false);
                }
                gainNode = audioCtx.createGain();
                gainNode.gain.value = muted ? 0 : 1;
                scriptNode = audioCtx.createScriptProcessor(1024, 0, 2);
                scriptNode.onaudioprocess = event => {
                    const outL = event.outputBuffer.getChannelData(0);
                    const outR = event.outputBuffer.getChannelData(1);
                    const len = outL.length;
                    let available = (audioWrite - audioRead) & AUDIO_MASK;
                    if (available < len) {
                        for (let i = 0; i < len; i++) {
                            if (i < available) {
                                outL[i] = leftRing[audioRead];
                                outR[i] = rightRing[audioRead];
                                audioRead = (audioRead + 1) & AUDIO_MASK;
                            } else {
                                outL[i] = 0;
                                outR[i] = 0;
                            }
                        }
                    } else {
                        for (let i = 0; i < len; i++) {
                            outL[i] = leftRing[audioRead];
                            outR[i] = rightRing[audioRead];
                            audioRead = (audioRead + 1) & AUDIO_MASK;
                        }
                    }
                };
                scriptNode.connect(gainNode);
                gainNode.connect(audioCtx.destination);
            } catch (_) {
                audioCtx = null;
            }
        }

        function resumeAudioIfNeeded() {
            if (silent) return;
            if (!audioCtx) ensureAudio();
            if (audioCtx && audioCtx.state === "suspended") {
                audioCtx.resume().catch(() => {});
            }
        }

        function setMuted(value) {
            muted = Boolean(value || silent);
            if (gainNode) gainNode.gain.value = muted ? 0 : 1;
            return muted;
        }

        // Initialize JSNES core
        const nes = new window.jsnes.NES({
            sampleRate,
            emulateSound: !silent,
            onFrame(framebuffer24) {
                for (let i = 0; i < NES_WIDTH * NES_HEIGHT; i++) {
                    fb32[i] = 0xFF000000 | framebuffer24[i];
                }
                ctx.putImageData(imageData, 0, 0);
            },
            onAudioSample(left, right) {
                if (silent) return;
                const next = (audioWrite + 1) & AUDIO_MASK;
                if (next === audioRead) {
                    // Drop oldest sample on overflow to keep latency bounded.
                    audioRead = (audioRead + 1) & AUDIO_MASK;
                }
                leftRing[audioWrite] = left;
                rightRing[audioWrite] = right;
                audioWrite = next;
            }
        });

        nes.loadROM(romBinary);

        const rawCheats = Array.isArray(options.nesCheats)
            ? options.nesCheats
            : (Array.isArray(options.cheats) ? options.cheats : entry.nesCheats);
        const cheats = mode === "god" ? normalizeCheats(rawCheats) : [];
        let cheatAppliedFrames = 0;
        let frameCount = 0;

        // Input state separation (keyboard vs gamepad vs synthetic) so releasing one never clobbers another
        const kbState = [new Uint8Array(8), new Uint8Array(8)];
        const padState = [new Uint8Array(8), new Uint8Array(8)];
        const synthState = [new Uint8Array(8), new Uint8Array(8)];
        const appliedState = [new Uint8Array(8), new Uint8Array(8)];
        let twoPlayerActive = false;

        function syncButton(pIdx, btn) {
            const pressed = (kbState[pIdx][btn] | padState[pIdx][btn] | synthState[pIdx][btn]) !== 0;
            const prev = appliedState[pIdx][btn] !== 0;
            if (pressed === prev) return;
            appliedState[pIdx][btn] = pressed ? 1 : 0;
            if (pressed) {
                nes.buttonDown(pIdx + 1, btn);
            } else {
                nes.buttonUp(pIdx + 1, btn);
            }
        }

        function syncAllButtons() {
            for (let p = 0; p < 2; p++) {
                for (let b = 0; b < 8; b++) syncButton(p, b);
            }
        }

        function clearAllInputs() {
            for (let p = 0; p < 2; p++) {
                kbState[p].fill(0);
                padState[p].fill(0);
                synthState[p].fill(0);
            }
            syncAllButtons();
        }

        // Keyboard bindings (zero-ghosting, aligned with fc_catalog.json):
        // 1P: WASD + J/Space (A/Fire) + K/U/H (B/Cannon) + Enter (Start) + ShiftLeft/Tab (Select)
        // 2P: Arrows + Numpad1/Slash/ShiftRight (A/Fire) + Numpad2/Period/Comma (B) + NumpadEnter/Backspace (Start) + Numpad0/Backslash (Select)
        // Note: Until 2P presses a 2P-specific key or 2nd gamepad connects, Arrow keys also steer 1P for effortless solo play!
        const P1_KEYS = {
            KeyW: BTN.UP,
            KeyS: BTN.DOWN,
            KeyA: BTN.LEFT,
            KeyD: BTN.RIGHT,
            KeyJ: BTN.A,
            Space: BTN.A,
            KeyK: BTN.B,
            KeyU: BTN.B,
            KeyH: BTN.B,
            Enter: BTN.START,
            ShiftLeft: BTN.SELECT,
            Tab: BTN.SELECT
        };

        const P2_ARROWS = {
            ArrowUp: BTN.UP,
            ArrowDown: BTN.DOWN,
            ArrowLeft: BTN.LEFT,
            ArrowRight: BTN.RIGHT
        };

        const P2_EXCLUSIVE_KEYS = {
            ShiftRight: BTN.A,
            Slash: BTN.A,
            Numpad1: BTN.A,
            Period: BTN.B,
            Comma: BTN.B,
            Numpad2: BTN.B,
            NumpadEnter: BTN.START,
            Backspace: BTN.START,
            Numpad0: BTN.SELECT,
            Backslash: BTN.SELECT
        };

        function handleKey(event, isDown) {
            if (event.metaKey || event.ctrlKey || event.altKey) return;
            const code = event.code;
            let handled = false;

            if (code in P1_KEYS) {
                kbState[0][P1_KEYS[code]] = isDown ? 1 : 0;
                handled = true;
            } else if (code in P2_EXCLUSIVE_KEYS) {
                if (isDown && !twoPlayerActive) {
                    twoPlayerActive = true;
                    // Release any arrow keys previously mirrored to P1
                    kbState[0][BTN.UP] = 0;
                    kbState[0][BTN.DOWN] = 0;
                    kbState[0][BTN.LEFT] = 0;
                    kbState[0][BTN.RIGHT] = 0;
                }
                kbState[1][P2_EXCLUSIVE_KEYS[code]] = isDown ? 1 : 0;
                handled = true;
            } else if (code in P2_ARROWS) {
                const btn = P2_ARROWS[code];
                if (twoPlayerActive) {
                    kbState[1][btn] = isDown ? 1 : 0;
                } else {
                    kbState[0][btn] = isDown ? 1 : 0;
                    kbState[1][btn] = isDown ? 1 : 0;
                }
                handled = true;
            }

            if (handled) {
                event.preventDefault();
                if (isDown) resumeAudioIfNeeded();
                syncAllButtons();
            }
        }

        const onKeyDown = e => handleKey(e, true);
        const onKeyUp = e => handleKey(e, false);
        const onPointerDown = () => {
            canvas.focus({ preventScroll: true });
            resumeAudioIfNeeded();
        };

        window.addEventListener("keydown", onKeyDown, { passive: false });
        window.addEventListener("keyup", onKeyUp, { passive: false });
        canvas.addEventListener("pointerdown", onPointerDown);

        // Dual controller API (called by gamepad.js or OriginalGameView.swift)
        function setController(playerIndex, mask) {
            const pIdx = playerIndex === 1 ? 1 : 0;
            const m = Number(mask) | 0;
            if (pIdx === 1 && m !== 0 && !twoPlayerActive) {
                twoPlayerActive = true;
            }
            if (m !== 0) resumeAudioIfNeeded();
            padState[pIdx].fill(0);
            for (let i = 0; i < MASK_TO_NES.length; i++) {
                const [bit, btn] = MASK_TO_NES[i];
                if ((m & (1 << bit)) !== 0) {
                    padState[pIdx][btn] = 1;
                }
            }
            syncAllButtons();
        }

        function setNesButton(playerIndex, button, pressed) {
            const pIdx = playerIndex === 1 ? 1 : 0;
            const btn = typeof button === "string" ? BTN[button.toUpperCase()] : button;
            if (btn === undefined || btn < 0 || btn > 7) return;
            if (pIdx === 1 && pressed) twoPlayerActive = true;
            if (pressed) resumeAudioIfNeeded();
            padState[pIdx][btn] = pressed ? 1 : 0;
            syncButton(pIdx, btn);
        }

        function tapSyntheticKey(keyName, durationMs = 80) {
            const map = {
                enter: [0, BTN.START],
                start: [0, BTN.START],
                select: [0, BTN.SELECT],
                shift: [0, BTN.SELECT],
                j: [0, BTN.A],
                a: [0, BTN.A],
                space: [0, BTN.A],
                " ": [0, BTN.A],
                k: [1, BTN.A],
                b: [0, BTN.B],
                up: [0, BTN.UP],
                down: [0, BTN.DOWN],
                left: [0, BTN.LEFT],
                right: [0, BTN.RIGHT],
                p: [0, BTN.START]
            };
            const target = map[String(keyName || "").toLowerCase()];
            if (!target) return;
            const [pIdx, btn] = target;
            synthState[pIdx][btn] = 1;
            syncButton(pIdx, btn);
            setTimeout(() => {
                if (destroyed) return;
                synthState[pIdx][btn] = 0;
                syncButton(pIdx, btn);
            }, durationMs);
        }

        // Emulation loop (60.0988 Hz fixed-timestep in interactive mode; 1 frame/tick in silent diagnostic mode)
        let running = true;
        let focused = true;
        let destroyed = false;
        let rafId = 0;
        let lastTime = 0;
        let accumulator = 0;

        function stepOneFrame() {
            if (cheats.length > 0) {
                applyCheats(nes, cheats);
            }
            nes.frame();
            frameCount++;
            if (cheats.length > 0) {
                const count = applyCheats(nes, cheats);
                if (count > 0) cheatAppliedFrames++;
            }
        }

        function tick(now) {
            if (destroyed) return;
            rafId = window.requestAnimationFrame(tick);
            if (!running || !focused) {
                lastTime = now;
                return;
            }
            if (silent) {
                stepOneFrame();
                return;
            }
            if (lastTime === 0) {
                lastTime = now;
                stepOneFrame();
                return;
            }
            let dt = now - lastTime;
            lastTime = now;
            if (dt > 100) dt = 100; // avoid spiral after sleep/tab switch
            accumulator += dt;
            let steps = 0;
            while (accumulator >= NES_FRAME_MS && steps < 3) {
                stepOneFrame();
                accumulator -= NES_FRAME_MS;
                steps++;
            }
        }

        function setFocus(isFocused) {
            focused = Boolean(isFocused);
            if (!focused) {
                clearAllInputs();
                if (audioCtx && audioCtx.state === "running") {
                    audioCtx.suspend().catch(() => {});
                }
            } else {
                lastTime = 0;
                accumulator = 0;
                canvas.focus({ preventScroll: true });
                if (audioCtx && audioCtx.state === "suspended" && !silent) {
                    audioCtx.resume().catch(() => {});
                }
            }
        }

        function setPaused(paused) {
            setFocus(!paused);
        }

        function pause() {
            setPaused(true);
        }

        function resume() {
            setPaused(false);
        }

        function destroy() {
            if (destroyed) return;
            destroyed = true;
            running = false;
            if (rafId) window.cancelAnimationFrame(rafId);
            window.removeEventListener("keydown", onKeyDown);
            window.removeEventListener("keyup", onKeyUp);
            canvas.removeEventListener("pointerdown", onPointerDown);
            clearAllInputs();
            if (scriptNode) {
                try { scriptNode.disconnect(); } catch (_) {}
                scriptNode.onaudioprocess = null;
                scriptNode = null;
            }
            if (gainNode) {
                try { gainNode.disconnect(); } catch (_) {}
                gainNode = null;
            }
            if (audioCtx) {
                audioCtx.close().catch(() => {});
                audioCtx = null;
            }
        }

        // Prime initial frame synchronously so canvas is immediately populated (non-black) before ready = true
        stepOneFrame();
        rafId = window.requestAnimationFrame(tick);
        canvas.focus({ preventScroll: true });

        const hostObj = {
            game: gameId,
            mode,
            runtime: "nes",
            source,
            ready: true,
            error: null,
            nes,
            canvas,
            get frameCount() { return frameCount; },
            setMuted,
            mute() { return setMuted(!muted); },
            restart() { location.reload(); },
            key: tapSyntheticKey,
            getCanvas() { return canvas; },
            getMeta() {
                return {
                    width: NES_WIDTH,
                    height: NES_HEIGHT,
                    frameRate: NES_FPS,
                    runtime: "nes"
                };
            },
            setController,
            setNesButton,
            setFocus,
            setPaused,
            pause,
            resume,
            stepFrames(n = 1) {
                const count = Math.max(1, Math.min(600, n | 0));
                for (let i = 0; i < count; i++) stepOneFrame();
                return frameCount;
            },
            readRam(addr) { return readNesRam(nes, parseHexOrInt(addr)); },
            writeRam(addr, val) { writeNesRam(nes, parseHexOrInt(addr), parseHexOrInt(val)); },
            getCheatState() {
                return {
                    active: mode === "god" && cheats.length > 0,
                    count: cheats.length,
                    appliedFrames: cheatAppliedFrames,
                    values: cheats.map(c => ({
                        address: "0x" + c.address.toString(16).padStart(4, "0"),
                        target: c.value,
                        current: readNesRam(nes, c.address),
                        label: c.label,
                        mode: c.mode
                    }))
                };
            },
            getDebugState() {
                return {
                    runtime: "nes",
                    game: gameId,
                    mode,
                    frameCount,
                    cheats: this.getCheatState()
                };
            },
            destroy
        };

        activeSession = hostObj;
        if (!window.tankHost) {
            window.tankHost = hostObj;
        }
        return hostObj;
    }

    const nesHostApi = {
        mount,
        BTN,
        NES_WIDTH,
        NES_HEIGHT,
        NES_FPS,
        setController(playerIndex, mask) {
            activeSession?.setController?.(playerIndex, mask);
        },
        setPaused(paused) {
            activeSession?.setPaused?.(paused);
        },
        getActive() { return activeSession; }
    };
    window.TankNesHost = nesHostApi;
    window.tankNesHost = nesHostApi;
    window.nesHost = nesHostApi;
    window.mountNesPlayer = mount;
})();

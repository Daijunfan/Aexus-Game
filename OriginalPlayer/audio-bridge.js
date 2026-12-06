(() => {
    "use strict";

    if (window.__tankAudioBridgeInstalled) return;
    window.__tankAudioBridgeInstalled = true;

    const silent = window.tankSilent === true;
    const handler = window.webkit?.messageHandlers?.tankAudio;
    let bridgeMuted = Boolean(silent || window.tankStartMuted);

    window.tankAudioBridge = {
        installed: true,
        silent,
        isMuted() {
            return bridgeMuted || silent;
        },
        setMuted(value) {
            bridgeMuted = Boolean(value || silent);
            return bridgeMuted;
        }
    };

    if ((!handler && !silent) || typeof AudioNode === "undefined") return;

    const originalConnect = AudioNode.prototype.connect;
    const originalDisconnect = AudioNode.prototype.disconnect;
    const captures = new WeakMap();
    const RealtimeContext = window.AudioContext || window.webkitAudioContext;
    if (!RealtimeContext) return;

    function encodeBytesToBase64(bytes) {
        const chunkSize = 0x2000;
        let binary = "";
        for (let i = 0; i < bytes.length; i += chunkSize) {
            const end = Math.min(i + chunkSize, bytes.length);
            binary += String.fromCharCode.apply(null, bytes.subarray(i, end));
        }
        return btoa(binary);
    }

    function terminal(context) {
        if (captures.has(context)) return captures.get(context);

        if (silent) {
            const sink = context.createGain();
            sink.gain.value = 0;
            originalConnect.call(sink, context.destination);
            captures.set(context, sink);
            return sink;
        }

        // Capture final stereo mix from both Ruffle WASM and JSNES WebAudio pipelines
        // and forward 1024-frame planar Float32 PCM blocks to AVAudioEngine via tankAudio.
        const tap = context.createScriptProcessor(1024, 2, 2);
        const planes = new Float32Array(2048);
        const byteView = new Uint8Array(planes.buffer);
        let useWebAudio = false;
        let pending = 0;

        tap.onaudioprocess = event => {
            const input = event.inputBuffer;
            const outLeft = event.outputBuffer.getChannelData(0);
            const outRight = event.outputBuffer.getChannelData(1);

            if (bridgeMuted) {
                outLeft.fill(0);
                outRight.fill(0);
                return;
            }

            const left = input.getChannelData(0);
            const right = input.numberOfChannels > 1 ? input.getChannelData(1) : left;

            if (useWebAudio) {
                outLeft.set(left);
                outRight.set(right);
                return;
            }

            outLeft.fill(0);
            outRight.fill(0);

            if (pending >= 4 || context.state !== "running") return;
            planes.set(left, 0);
            planes.set(right, 1024);
            const pcm = encodeBytesToBase64(byteView);
            pending += 1;
            handler.postMessage({ pcm, rate: context.sampleRate })
                .then(accepted => {
                    if (!accepted) useWebAudio = true;
                })
                .catch(() => {
                    useWebAudio = true;
                })
                .finally(() => {
                    pending -= 1;
                });
        };

        originalConnect.call(tap, context.destination);
        captures.set(context, tap);
        return tap;
    }

    AudioNode.prototype.connect = function(destination, ...ports) {
        if (destination === this.context.destination
            && this.context instanceof RealtimeContext
            && (silent || typeof this.context.createScriptProcessor === "function")) {
            originalConnect.call(this, terminal(this.context), ...ports);
            return destination;
        }
        return originalConnect.call(this, destination, ...ports);
    };

    AudioNode.prototype.disconnect = function(...args) {
        if (args.length && args[0] === this.context.destination && captures.has(this.context)) {
            args[0] = captures.get(this.context);
        }
        return originalDisconnect.apply(this, args);
    };

    if (handler) {
        const stopNativeAudio = () => {
            handler.postMessage({ stop: true }).catch(() => {});
        };
        window.addEventListener("pagehide", stopNativeAudio);
        window.addEventListener("beforeunload", stopNativeAudio);
    }
})();

(() => {
    "use strict";

    const silent = window.deSilent === true;
    const handler = window.webkit?.messageHandlers?.deAudio;
    if ((!handler && !silent) || typeof AudioNode === "undefined") return;

    const originalConnect = AudioNode.prototype.connect;
    const originalDisconnect = AudioNode.prototype.disconnect;
    const captures = new WeakMap();
    const RealtimeContext = window.AudioContext || window.webkitAudioContext;
    if (!RealtimeContext) return;

    function terminal(context) {
        if (captures.has(context)) return captures.get(context);

        if (silent) {
            const sink = context.createGain();
            sink.gain.value = 0;
            originalConnect.call(sink, context.destination);
            captures.set(context, sink);
            return sink;
        }

        const tap = context.createScriptProcessor(1024, 2, 2);
        let useWebAudio = false;
        let pending = 0;
        tap.onaudioprocess = event => {
            const input = event.inputBuffer;
            const left = input.getChannelData(0);
            const right = input.getChannelData(1);
            if (useWebAudio) {
                event.outputBuffer.getChannelData(0).set(left);
                event.outputBuffer.getChannelData(1).set(right);
                return;
            }
            if (pending >= 4 || context.state !== "running") return;
            const planes = new Float32Array(left.length * 2);
            planes.set(left);
            planes.set(right, left.length);
            const bytes = new Uint8Array(planes.buffer);
            let bin = "";
            for (let i = 0; i < bytes.length; i += 512) {
                bin += String.fromCharCode(...bytes.subarray(i, i + 512));
            }
            const pcm = btoa(bin);
            pending += 1;
            handler.postMessage({ pcm, rate: context.sampleRate })
                .then(accepted => { if (!accepted) useWebAudio = true; })
                .catch(() => { useWebAudio = true; })
                .finally(() => { pending -= 1; });
        };

        originalConnect.call(tap, context.destination);
        captures.set(context, tap);
        return tap;
    }

    AudioNode.prototype.connect = function(destination, ...ports) {
        if (destination === this.context.destination && this.context instanceof RealtimeContext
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
        window.addEventListener("pagehide", () => {
            handler.postMessage({ stop: true }).catch(() => {});
        });
    }
})();

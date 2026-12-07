(() => {
    "use strict";

    const silent = window.marioSilent === true || window.marioAudioClosed === true;
    const handler = window.webkit?.messageHandlers?.marioAudio;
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
            if (window.marioAudioClosed === true) {
                for (let channel = 0; channel < event.outputBuffer.numberOfChannels; channel += 1) {
                    event.outputBuffer.getChannelData(channel).fill(0);
                }
                return;
            }
            const input = event.inputBuffer;
            const left = input.getChannelData(0);
            const right = input.numberOfChannels > 1 ? input.getChannelData(1) : left;
            if (useWebAudio) {
                event.outputBuffer.getChannelData(0).set(left);
                event.outputBuffer.getChannelData(1).set(right);
                return;
            }
            if (pending >= 4 || context.state !== "running") return;
            const planes = new Float32Array(left.length * 2);
            planes.set(left);
            planes.set(right, left.length);
            const pcm = btoa(String.fromCharCode(...new Uint8Array(planes.buffer)));
            pending += 1;
            handler.postMessage({pcm, rate: context.sampleRate})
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
            handler.postMessage({stop: true}).catch(() => {});
        });
    }
})();

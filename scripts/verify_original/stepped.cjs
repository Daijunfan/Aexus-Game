'use strict';

// Installed before Ruffle binds the browser APIs. Chrome owns loading and
// native input. Only the foreground animation pump and its clock are stepped.
function installPump() {
    const nativeRAF = window.requestAnimationFrame.bind(window);
    const nativeNow = performance.now.bind(performance);
    let virtual = false, now = nativeNow(), nextId = 0;
    const callbacks = new Map();
    let lines = [];
    function dispatch(stamp) {
        now = stamp;
        const ids = Array.from(callbacks.keys());
        for (const id of ids) {
            const fn = callbacks.get(id);
            if (!fn) continue;
            callbacks.delete(id);
            fn.call(window, stamp);
        }
    }
    window.requestAnimationFrame = fn => {
        callbacks.set(++nextId, fn);
        return nextId;
    };
    window.cancelAnimationFrame = id => callbacks.delete(id);
    Object.defineProperty(performance, 'now', {
        configurable: true, value: () => virtual ? now : nativeNow(),
    });
    function live(stamp) {
        if (virtual) return;
        dispatch(stamp);
        nativeRAF(live);
    }
    nativeRAF(live);
    window.fastAudit = {
        start() {
            const api = window.hoboHost.player.ruffle();
            if (document.hidden || api.metadata?.frameRate !== 25) throw Error('Expected visible 25 fps movie');
            window.hoboHost.player.focus();
            api.volume = 0;
            api.traceObserver = line => {
                if (line.startsWith('HOBO_')) lines.push(line);
            };
            virtual = true;
        },
        step() {
            dispatch(now + 40);
            const batch = lines;
            lines = [];
            return batch;
        },
    };
}

module.exports = { installPump };

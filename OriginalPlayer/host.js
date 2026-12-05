"use strict";
window.RufflePlayer = window.RufflePlayer || {};
window.RufflePlayer.config = {publicPath:"./player/", autoplay:"on", unmuteOverlay:"hidden", splashScreen:false, polyfills:false, allowScriptAccess:false, allowNetworking:"internal", openUrlMode:"deny", contextMenu:"off", letterbox:"on", quality:"high", backgroundColor:"#000000", preferredRenderer:"canvas", backgroundExecutionMode:window.hoboSilent ? "mainThread" : "none"};
window.addEventListener("DOMContentLoaded", async () => {
    const stage = document.getElementById("stage");
    const player = window.RufflePlayer.newest().createPlayer();
    player.tabIndex = 0;
    stage.appendChild(player);
    const api = player.ruffle();
    const host = window.hoboHost = {
        player, ready:false,
        key(key) {
            const code = "Key" + key.toUpperCase();
            const options = {key,code,keyCode:key.toUpperCase().charCodeAt(0),which:key.toUpperCase().charCodeAt(0),bubbles:true,composed:true};
            player.focus(); player.dispatchEvent(new KeyboardEvent("keydown", options));
            setTimeout(() => player.dispatchEvent(new KeyboardEvent("keyup", options)), 60);
        },
        mute() {api.volume = api.volume > 0 ? 0 : 1;},
        restart() {location.reload();}
    };
    try {
        if (window.hoboSilent) {
            player.addEventListener("loadedmetadata", () => { api.volume = 0; }, {once:true});
            api.volume = 0;
        }
        await api.load({url:"./original.swf"});
        if (window.hoboSilent) api.volume = 0;
        player.focus();
        host.ready = true;
    } catch (error) {
        host.error = String(error);
        stage.textContent = "Hobo could not load. " + host.error;
        stage.id = "error";
    }
});

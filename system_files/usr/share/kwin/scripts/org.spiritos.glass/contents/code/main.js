// Every normal window becomes translucent. Left alone: full-screen windows (games
// and films need exact colors and the direct path to the screen), games and video
// players, and programs that already draw glass themselves through Kvantum.
const OPACITY = 0.88;
const SOLID = /^(steam_app_|gamescope|haruna|mpv|vlc|org\.kde\.haruna|spirit-oobe|spirit-setup)/i;
const OWN_GLASS = /^(org\.kde\.)?(dolphin|konsole|kate|kwrite|gwenview|okular|kcalc|ark|spectacle|polkit-kde.*|kdialog)$/i;

// Draw their own see-through background; just under 1 so the blur goes behind them.
const OWN_TRANSLUCENT = /^spirit-welcome$/i;

function update(w) {
    if (!w.managed || !(w.normalWindow || w.dialog)) {
        return;
    }
    const name = String(w.resourceClass);
    if (!w.fullScreen && OWN_TRANSLUCENT.test(name)) {
        w.opacity = 0.99;
        return;
    }
    w.opacity = w.fullScreen || SOLID.test(name) || OWN_GLASS.test(name) ? 1 : OPACITY;
}
function watch(w) {
    update(w);
    w.fullScreenChanged.connect(() => update(w));
    if (w.windowClassChanged) {
        w.windowClassChanged.connect(() => update(w));
    }
}
workspace.windowList().forEach(watch);
workspace.windowAdded.connect(watch);

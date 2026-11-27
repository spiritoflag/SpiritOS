// First-login layout: full-width frosted taskbar, Start and apps centered.
var panel = new Panel;
panel.location = "bottom";
panel.height = 48;
panel.floating = false;
panel.floatingApplets = true; // popups keep a gap above the taskbar
panel.lengthMode = "fill";
panel.opacity = "translucent";

panel.addWidget("org.kde.plasma.panelspacer");
panel.addWidget("org.spiritos.start");

var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "preferred://filemanager",
    "preferred://browser",
    "applications:steam.desktop",
    "applications:net.lutris.Lutris.desktop",
    "applications:org.kde.konsole.desktop"
]);
tasks.writeConfig("iconSpacing", 0);

panel.addWidget("org.kde.plasma.panelspacer");
panel.addWidget("org.kde.plasma.systemtray");
var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("autoFontAndSize", false);
clock.writeConfig("fontFamily", "Inter");
clock.writeConfig("fontSize", 9);
clock.writeConfig("fontWeight", 400);
panel.addWidget("org.kde.plasma.showdesktop");

var all = desktops();
for (var i = 0; i < all.length; i++) {
    all[i].wallpaperPlugin = "org.kde.image";
    all[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    all[i].writeConfig("Image", "file:///usr/share/wallpapers/SpiritNight");
    // Desktop icons flow top to bottom from the left, like Windows.
    all[i].currentConfigGroup = ["General"];
    all[i].writeConfig("arrangement", 1);
}

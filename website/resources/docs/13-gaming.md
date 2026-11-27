---
title: Gaming
section: Gaming
---

# Gaming

Everything for gaming is already installed. Most of it comes from
**Bazzite**, which is built for gaming first.

| | |
|---|---|
| **Steam** | With Proton, to play Windows games. Downloads its own client at the first start. |
| **Lutris** | One place for games from Epic, GOG, EA, Ubisoft, Battle.net, emulators and more. |
| **Heroic Games Launcher** | Epic Games, GOG and Amazon Prime Gaming. |
| **ProtonPlus** | Install other Proton versions (Proton-GE and others). |
| **MangoHud** | FPS, temperatures and usage on top of the game. |
| **gamescope, vkBasalt, GameMode** | Upscaling, filters and performance mode. |
| **Controllers** | Xbox, PlayStation, Switch, 8BitDo, steering wheels and more work when you plug them in. |

## Steam

1. Open **Steam** from the taskbar and sign in.
2. Install a game and press **Play**. Windows games use Proton automatically.

If a game does not start, choose another Proton version: right-click the game
→ *Properties* → *Compatibility* → *Force the use of a specific Steam Play
compatibility tool*. Proton-GE often helps.

Check games on [ProtonDB](https://www.protondb.com).

## Launch options

In Steam: right-click the game → *Properties* → *Launch options*.

| Launch option | Does |
|---|---|
| `game-performance %command%` | Switches the computer to the performance power profile while the game runs. |
| `mangohud %command%` | Shows the MangoHud overlay. |
| `spirit-dlss %command%` | **NVIDIA:** uses the newest DLSS (Super Resolution, Ray Reconstruction, Frame Generation) instead of the one the game ships. |
| `gamemoderun %command%` | Feral GameMode. Use it *or* `game-performance`, not both. |

In Lutris, put `game-performance` in *Configure → System options → Command
prefix*.

## Other stores

Use **Heroic** for Epic and GOG, or **Lutris** for everything else. Store
installers like Battle.net, EA App or Ubisoft Connect can also be installed
with a double-click on their `.exe` ("Run as game (Proton)").

## Anti-cheat

Games with *Easy Anti-Cheat* or *BattlEye* work only if the game's makers
allow Linux. Games with kernel anti-cheat (Valorant, some Call of Duty and
Battlefield titles, and others) do not run. Check
[areweanticheatyet.com](https://areweanticheatyet.com).

## Useful commands

```bash
ujust fix-proton-hang       # a game froze: stop all Wine/Proton processes
ujust check-anticheat       # does this computer meet Easy Anti-Cheat's needs?
ujust setup-decky           # Decky Loader plugins for Steam Gaming Mode
ujust get-emudeck           # EmuDeck, for emulators
ujust setup-sunshine        # stream your games to other devices
```

All gaming commands are in [Terminal commands](terminal-commands#gaming).
*They come from Bazzite.*

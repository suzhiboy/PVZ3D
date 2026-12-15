<h1 align="center">PVZ3D · Garden Defense 3D</h1>

<p align="center"><b>A first-person Plants vs. Zombies fan game</b>　·　<a href="README.md">简体中文</a></p>

<p align="center">
  <a href="https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Windows-x64.zip"><img src="https://img.shields.io/badge/Windows_x64-Download_ZIP-21664a?style=for-the-badge&amp;labelColor=123b34" alt="Download for Windows x64"></a>
  <a href="https://suzhiboy.loc.cc/PVZ3D/"><img src="https://img.shields.io/badge/Web-Play_demo-ffce68?style=for-the-badge&amp;labelColor=123b34" alt="Play the browser demo"></a>
  <a href="https://github.com/suzhiboy/PVZ3D/releases/latest"><img src="https://img.shields.io/github/v/release/suzhiboy/PVZ3D?style=for-the-badge&amp;labelColor=123b34&amp;color=437c79" alt="Latest release"></a>
</p>

<p align="center"><a href="https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Showcase.mp4">15-second animation preview</a> · <a href="https://github.com/suzhiboy/PVZ3D/releases/latest">Release notes</a> · <a href="https://github.com/suzhiboy/PVZ3D/issues">Report a problem</a></p>

![A wave approaches the front lawn, seen from behind the sunflowers in Endless mode](docs/media/endless.png)

You’re standing behind a row of sunflowers when the far lane turns red on your minimap. Sprint across the lawn, plant a Wall-nut in the gap and grab some sun on the way back. Between waves, you can walk through the house or climb the chimney to scout from the roof.

**Both editions use Simplified Chinese in game.** Use a keyboard and mouse. Progress stays local to each edition.

| Edition | What you can play | How to start |
| --- | --- | --- |
| [Windows x64](https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Windows-x64.zip) | 12 levels across three chapters, Endless, a shop and a 3D almanac | Extract the ZIP and run `PVZ3D.exe`. No editor required. |
| [Browser demo](https://suzhiboy.loc.cc/PVZ3D/) | The original Three.js prototype with three levels, including the pool | Play online or open the [offline HTML](https://github.com/suzhiboy/PVZ3D/releases/latest/download/PVZ3D-Web.html) in a desktop browser. |

## Pick a team for the yard

| Scout the next wave | Build your deck |
| :--- | :--- |
| ![Enemy lineup and arrival times in the final pool level](docs/media/preview.png) | ![All 54 plants in the seed chooser](docs/media/cards.png) |
| Check when each enemy arrives. The game has 26 zombie types, including the summoned backup dancer. | Bring up to nine of 54 plants. Look for 对空 to find cards that can hit airborne targets. |
| **Backyard pool** | **Midnight lawn** |
| ![A Threepeater on a lily pad covers the pool](docs/media/pool.png) | ![Mushrooms and a Wall-nut hold a lane at night](docs/media/night.png) |
| Place a Lily Pad first to grow a Threepeater on water. It can cover both adjacent lanes. | The sky drops less sun at night. Try a Sun-shroom to keep your early defenses affordable. |

## Play your first round

On Windows, choose **前院 · 清晨** (Morning), then **选择植物** (Choose plants). Keep the suggested deck and select **开始防守** (Start). Plant a Sunflower close to the house. When the first zombie appears, place a Peashooter in its lane.

| Action | Windows controls |
| --- | --- |
| Move, sprint, jump | `WASD` or arrows, `Shift`, Space |
| Select a card, plant, remove | `1–9` or wheel, left click or `R`, `Q` |
| Collect sun or coins, open doors, climb the chimney | `E`. Nearby pickups collect automatically. |
| Push a zombie back | Right click or `F` |
| Show grid, speed up an empty lawn, pause | Hold `Tab`, hold `T` for 3× speed, `Esc` |

The browser demo uses `1–7` to select a card and left click or `F` to plant. Click inside the window to capture the mouse and press `Esc` to release it.

## Run from source

- **Godot 4.7.2** — Import [project.godot](godot/project.godot), let the assets finish importing and press `F5`. Run [checks.ps1](godot/tools/checks.ps1) with PowerShell 7 and `-Godot <path-to-godot>` for 23 checks, including a scripted campaign run. See the [Godot guide](godot/README.md) and [level format](godot/docs/level-authoring.md) in Chinese.
- **Three.js and TypeScript** — Run `npm ci` and `npm run dev` at the repository root. Use `npm test` for the browser project's unit tests and `npm run build:file` to generate `dist/pvz3d.html`. See the [browser guide](docs/browser.md).

To hear about new builds, choose **Watch → Custom → Releases** on GitHub. When [reporting a bug](https://github.com/suzhiboy/PVZ3D/issues), include your edition, level and steps to reproduce it.

---

Unofficial fan project. Plants vs. Zombies and its characters belong to PopCap Games / Electronic Arts. **Model by Florenkin / PVZ_3d** · [Model credits and terms](godot/assets/zombies/normal_zombie_CREDITS.md) · [Music notes](godot/README.md#音乐)

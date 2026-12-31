[![Deploy web build](https://github.com/NuwanJ/threads-of-ruin/actions/workflows/deploy-web.yml/badge.svg)](https://github.com/NuwanJ/threads-of-ruin/actions/workflows/deploy-web.yml)

# Threads of Ruin

A 2D action survival game made with Godot 4.5. You play Rand al'Thor, who fights
with a staff and weaves fire, air and earth drawn from the Source. Every weave
adds Taint, and at 100% Taint Rand's mind breaks.

## Missions

1. **Winternight**: defend three villagers through waves of Trollocs.
2. **Taren Ferry**: cross the forest and river while the Myrddraal hunts you.
3. **The Stedding**: reach the stedding while evading the Red Sister.

There are three difficulty levels: Soldier (easy), Dedicated (normal) and
Asha'man (hard).

## Controls

| Action | Input |
| --- | --- |
| Move | WASD or arrow keys |
| Aim | Mouse |
| Staff strike | Right mouse button |
| Toggle channeling | Space or Shift |
| Select fire / air / earth thread | `1` / `2` / `3` or `Q` / `E` / `R` |
| Cast weave | Left mouse button |

To cast, start channeling, select two threads, then press the left mouse button.

| Threads | Weave |
| --- | --- |
| Fire + Fire | Fireball |
| Air + Air | Gale Gust |
| Earth + Earth | Earth Eruption |
| Fire + Air | Storm Bolt |
| Fire + Earth | Scorched Earth |
| Air + Earth | Stone Wall |

## Run the game

You need [Godot 4.5](https://godotengine.org/download/archive/), standard build.
The project was made with 4.5.2.

Open Godot, import `project.godot`, then press F5. Or use a terminal:

```bash
godot --path . --import   # first time only
godot --path .
```

## Build for the web

These commands need `make`. `make install` supports macOS only.

| Command | Result |
| --- | --- |
| `make install` | Installs Godot with Homebrew if it is missing, and the matching web export templates (download over 1 GB) |
| `make build` | Imports the assets |
| `make export` | Exports the web version to `build/web` |

Homebrew installs the latest Godot, which can be newer than 4.5. To use a
specific version, pass its path to each command:

```bash
make install GODOT=/Applications/Godot.app/Contents/MacOS/Godot
make export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
```

The exported game must be served over HTTP. Opening `index.html` directly does
not work. To test it locally, run this command and open <http://localhost:8000>:

```bash
python3 -m http.server 8000 --bind 127.0.0.1 --directory build/web
```

## Deploy to GitHub Pages

Each push to `main` runs [deploy-web.yml](.github/workflows/deploy-web.yml),
which exports the web version and publishes it to GitHub Pages. You can also
start it from the **Actions** tab.

Before the first run, open **Settings > Pages** in the GitHub repository and set
**Source** to **GitHub Actions**.

## Project structure

| Path | Contents |
| --- | --- |
| `assets/` | Sprites, audio, fonts and shaders |
| `scenes/` | Levels, entities and UI scenes |
| `scripts/` | Game logic in GDScript |
| `pillowfort/` | Gamepad and storage helpers for the Pillowfort web player |

Commit the `*.import` and `*.uid` files that Godot creates. The project needs them.

## Licenses

See [LICENSES.txt](LICENSES.txt) for third-party license notices.

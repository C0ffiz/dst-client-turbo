# DST Client Turbo

A client mod for *Don't Starve Together* that makes your own game faster. **Only you install it**, and it works on any server. In all 11 languages of the game.

In development, not on the Steam Workshop yet. The companion of [DST Server Turbo](https://github.com/C0ffiz/dst-server-turbo), whose [roadmap](https://github.com/C0ffiz/dst-server-turbo/blob/main/ROADMAP.md) covers both.

## Install

1. The mod: until it is on the Workshop, copy this folder to the game's `mods` folder as `dst-client-turbo` and turn it on in Mods.
2. The accelerated engine, optional, for the FPS limit and smooth animation. On Windows, with the game closed, run this in PowerShell:

```powershell
iwr -useb https://raw.githubusercontent.com/C0ffiz/dst-server-turbo/main/install.ps1 | iex
```

It is the same engine and the same installer as the server mod's. After a game update, or to uninstall, run it again.

## What it does

Click the icon, in the main menu or in the game, or write `/turbo` in the chat.

- **My PC**: whether the engine is on, FPS limit, smooth animation, faster response, faster loading, updates per second in the worlds you open, what each of your mods weighs right now, and the latest freezes.
- **World** and **Screen**: 29 things to turn off or change, one by one or with four presets: snow, rain, swaying trees, sanity colors, how bright the night looks, how fast the camera turns, and whether it stays right on your character instead of catching up.
- **Mods**: turn your client mods on and off during the game, and come back to the same place without the menu.

Lists also scroll at the same speed at any FPS. The game moves them a fixed part per frame: 0.30 s at 30 FPS, 0.15 at 60 and 0.08 at 120 for 90% of the way. Now it is always about 0.15. The same goes for the snow of the main menu in winter, which fell twice as fast at 120 FPS.

On a server that has DST Server Turbo there is a single menu, the server's, with the "My PC" page in it. The choices both have in common are saved in one place. With version 1.4.0 or older of it, there are two icons.

Nothing is sent anywhere. The choices, the loading times and the freezes stay in `client_save`, on your PC.

## Faster response

How long from the key to the first visible movement, in milliseconds, average of 4 to 8 times:

| | Game | With "Faster response" |
| --- | ---: | ---: |
| Your own world: walk | 41 | 4 |
| Your own world: pick up | 40 | 5 |
| Your own world: turn around | 19 | 5 |
| Server at 46 ms: walk | 57 | 7 |
| Server at 46 ms: pick up, attack | 50 | 6 |
| Server at 46 ms: turn around | 19 | 8 |

Two things take that time. The game only looks at the movement keys 30 times per second; here they count in the frame they change, also when an action lets go of the character with the key already down. And most animations start with 2 or 3 frames that look just like standing still; they are skipped, on your screen only.

The speed of walking, attacking and working stays the same, and the time an action holds the character (200 ms to pick something up) belongs to the game. When your PC is the server, animations whose end decides something, such as chopping or eating, are left alone. On a server, it needs the game's lag compensation, which is on by default.

## Faster loading

To use a file, the game asks every mod that is on whether it has one with that name, and only then uses its own. That is more than ten thousand files and two thousand scripts, times the number of mods, and it starts over every time you go through the main menu. This mod remembers the answers.

| On the author's PC, with 35 client mods | Without | With |
| --- | ---: | ---: |
| Main menu to a world | 27 s | 17 s |
| Main menu to a world, with the character in the caves | 43 s | 25 s |
| World back to the main menu | 21 s | 11 s |

Counted from the loading screen on. The first and the last are medians of 5 trips each way, alternating, with no overlap between the two; the caves are one trip each. The more mods, the bigger the gain. Textures and sounds take as long as before.

A remembered answer is only used while nothing that could change it has changed:

| What changed | What happens |
| --- | --- |
| The game's version | everything is forgotten |
| A Workshop mod's version, or a new mod | only that mod is asked again |
| A file added to or removed from a mod in the `mods` folder | only that subfolder is asked again, by its date |
| A Workshop mod without a file list (`forcemanifest = false`) | it is always asked, as the game does |
| Which mods are on, or their order | nothing to ask: what each one has is remembered separately |

Files that some mod replaces are never remembered: the game looks for them as usual. So do all the others if a game update changes how it searches, if the saved list is damaged, or if anything here fails.

## What weighs

While the "My PC" page is open, the tasks, components and widgets that come from mods are timed; when it closes, everything goes back to what it was. What mods do in response to events is not counted. 10 ms per second is 1% of one processor core.

## Where to make changes

| File | What it has |
| --- | --- |
| `modmain.lua` | connects the parts to the game |
| `scripts/client_turbo/guia.lua` | what is known about each mod's files. Nothing from the game in it, so it runs outside |
| `scripts/client_turbo/arquivos.lua` | connects it to the game's searches for files and scripts |
| `scripts/client_turbo/cronometro.lua` | how long each part of a loading takes |
| `scripts/client_turbo/desempenho.lua` | FPS limit, smooth animation and updates per second |
| `scripts/client_turbo/peso.lua` | what each mod weighs, and the freezes |
| `scripts/client_turbo/resposta.lua` | faster response: the movement keys, and the still frames of the animations |
| `scripts/client_turbo/ritmo.lua` | lists and the menu's snow at the same speed at any FPS |
| `scripts/client_turbo/menu.lua`, `meu_pc.lua` | the icon and the menu, and the "My PC" page |
| `scripts/client_turbo/painel/` | the screen, the graphics and the reconnection: copies from DST Server Turbo, made by `ferramentas/copiar.py`. Change them there |
| `scripts/client_turbo/textos/` | the texts, written by `ferramentas/textos.py`, which has all the languages side by side |
| `arte/` | `desenhar.py` makes the PNGs; `converter.mjs` makes the `.tex` files |
| `tests/` | `guia.lua`: thousands of random changes to mods, comparing every answer with a full search, `lua5.1 tests/guia.lua`. `rodar.py`: the screens, alone and with the server mod, against the game's real scripts |

The code, its comments and its logs are in Portuguese; the documentation is in English.

Rules of the game, measured here:

- `TheSim:GetRealTime` only counts whole seconds. On Windows, `os.clock` counts real time in milliseconds, and keeps counting when the game restarts its scripts.
- Asking a Workshop mod for a file takes 12 µs; a mod in the `mods` folder, 42; a Workshop mod without a file list, 136.
- `TheSim:GetFileModificationTime` works on folders inside `mods`, but not inside the Workshop's folder, nor for the game's own scripts.
- `gamelogic.lua` is loaded after the mods: `ShowLoading` and its other functions do not exist yet in `modmain.lua`.
- The game restarts its scripts once when joining on the surface, and twice when the character is in the caves.
- In the main menu, server mods are not loaded.

Not affiliated with Klei Entertainment. MIT license, with no warranty of any kind.

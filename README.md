# DST Client Turbo

A client mod for *Don't Starve Together* that makes the game itself faster, starting with loading. **Only you install it**, and it works on any server. The companion of [DST Server Turbo](https://github.com/C0ffiz/dst-server-turbo), whose [roadmap](https://github.com/C0ffiz/dst-server-turbo/blob/main/ROADMAP.md) covers both.

In development, not on the Steam Workshop yet.

## What it does

**Faster loading.** To use a file, the game asks every mod that is on whether it has one with that name, and only then uses its own. That is more than ten thousand files and two thousand scripts, times the number of mods, and it starts over every time you go through the main menu. This mod remembers the answers.

| On the author's PC, with 35 client mods | Without | With |
| --- | ---: | ---: |
| Main menu to a world | 27 s | 17 s |
| Main menu to a world, with the character in the caves | 43 s | 25 s |
| World back to the main menu | 21 s | 11 s |

Counted from the loading screen on. The first and the last are medians of 5 trips each way, alternating, with no overlap between the two; the caves are one trip each.

The more mods, the bigger the gain. Textures and sounds take as long as before.

It also times each part of every loading. The last 30 are in `client_save/client_turbo_tempos`, only on your PC, and a line starting with `[Turbo]` goes to the game's log.

To try it before it is on the Workshop, copy this folder to the game's `mods` folder as `dst-client-turbo` and turn it on in Mods. The option "Faster loading" turns that part off.

## Why the answer is still the right one

A remembered answer is only used while nothing that could change it has changed:

| What changed | What happens |
| --- | --- |
| The game's version | everything is forgotten |
| A Workshop mod's version, or a new mod | only that mod is asked again |
| A file added to or removed from a mod in the `mods` folder | only that subfolder is asked again, by its date |
| A Workshop mod without a file list (`forcemanifest = false`) | it is always asked, as the game does |
| Which mods are on, or their order | nothing to ask: what each one has is remembered separately |

Files that some mod replaces are never remembered: the game looks for them as usual. So do all the others if a game update changes how it searches, if the saved list is damaged, or if anything here fails.

## Where to make changes

| File | What it has |
| --- | --- |
| `modmain.lua` | connects the parts to the game |
| `scripts/client_turbo/guia.lua` | what is known about each mod. Nothing from the game in it, so it runs outside |
| `scripts/client_turbo/arquivos.lua` | connects it to the game's searches for files and scripts |
| `scripts/client_turbo/cronometro.lua` | how long each part of a loading takes |
| `tests/guia.lua` | thousands of random changes to mods, comparing every answer with a full search: `lua5.1 tests/guia.lua` |

The code, its comments and its logs are in Portuguese; the documentation is in English.

Rules of the game, measured here:

- `TheSim:GetRealTime` only counts whole seconds. On Windows, `os.clock` counts real time in milliseconds, and keeps counting when the game restarts its scripts.
- Asking a Workshop mod for a file takes 12 µs; a mod in the `mods` folder, 42; a Workshop mod without a file list, 136.
- `TheSim:GetFileModificationTime` works on folders inside `mods`, but not inside the Workshop's folder, nor for the game's own scripts.
- `gamelogic.lua` is loaded after the mods: `ShowLoading` and its other functions do not exist yet in `modmain.lua`.
- The game restarts its scripts once when joining on the surface, and twice when the character is in the caves.

Not affiliated with Klei Entertainment. MIT license, with no warranty of any kind.

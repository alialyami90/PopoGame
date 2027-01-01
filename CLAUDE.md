# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A police chase game for phones (iOS and Android), built in Godot 4.7.2. The player is the police, chasing a suspect who is escaping by car.

**State as of 2027-01-01:** a playable game in `highway-chase/`, tried by the owner on Windows and on an Android phone. It has a menu, unlockable cars and power-ups, six star levels of suspects, four ways to lose, music and a settings screen. An iPhone version has not been built yet. Prices, payouts and difficulty numbers are first guesses that the owner has not confirmed.

## The game: `highway-chase/`

The game starts in `menu/menu.tscn`. The chase alone is `main.tscn`. Both are only a root node; everything is built in code. Double-click `Play Highway Chase.bat` to play, or `Play with everything unlocked.bat` for all cars and power-ups on a separate save. The launcher imports assets only the first time, so run the import command below after every pull. Renderer: Compatibility (OpenGL), chosen for phones.

- `highway.gd`: endless road. Everything uses road coordinates: `s` metres along, `x` metres right of our middle lane, `h` height. `at()` and `frame()` convert them to world space. Scenery is built in 48 m chunks. Bends come from `curvature()`. `rebase()` moves the origin back on long drives, so never store world positions without shifting them. New chunks are worked out on a second thread: `_plan()` may only do sums and fill arrays, and everything that touches nodes, meshes or materials belongs in `_place()`, in small `pieces` of one per frame.
- `warm.gd` (`Warmup`): the short cover before the menu. It shows every material once in every mix of lights, because the first sight of one freezes the picture while the driver prepares it. It finds materials in the scene tree by itself, so build anything that appears mid-chase (a new effect, a new kind of car) before the chase and hide it. Never call `load()` for something big during a chase.
- `main.gd`: driving, suspect, traffic, collisions, camera and keys. On a PC: arrows or A, D and S steer and brake, space slides, 1 to 4 use the power-ups, Esc pauses, L changes the look, P the PS1 filter, H hides the display. The mouse works as a thumb.
- `steering.gd` (`Steering`): how the police car turns. Free steering is the default: the car goes where it points and nothing follows the bends for the player. Assisted keeps it on the road by itself. The feel is set by the numbers at the top. After changing them, run `res://test/steering.tscn`. `Steering.aim()` steers for the autopilot.
- `contact.gd` (`Contact`): how cars touch each other and the barriers. Each car is a turned box of its model's true size (`BOX` in `car.gd`, so measure again if a model changes). `_collide()` in `main.gd` passes on the blow, then `part()` separates cars until nothing overlaps. Turn a knocked car through `twist`, never by setting its angle at once, or the boxes sink into each other.
- `gfx.gd`: everything about the picture that is not a model: the `LOOKS` table (every colour, fog, light and grading value for the two looks, golden hour and night; the owner does not want a day look), sky, bloom, lamps, particles, skid marks, and the automatic quality steps for slow phones (`_pace()`, which remembers the step in `user://quality.txt`).
- `sound.gd` (`CarAudio`): all sound. It works from the cars' movement: a five-speed gearbox sets the engine speed, and the recordings nearest to that speed are blended. Tyres follow the tail angle and cornering force; `SLIP` and `LAT` set when they squeal. `main.gd` only calls `update()` and `bang()`, and sets `scraping`; `steering.gd` sets `bend`. `snd` holds the players by file name.
- `music.gd` (`Music`): all music and menu sounds, on a node outside the scene so a tune carries on into the menu. `menu.gd` tells it what happens (`Music.chase()`, `follow()`, `win()`, `lose()`), and menu buttons call `Music.tap("pick")`. Each chase tune is three files that play together: `drive`, `riff` and `brass`; `follow()` brings in the last two as you close up. Sound groups: `Music`, and `Sound`, which holds `Game` (the car sounds, silent while parked) and `Taps`. Never fade the Master group, or the music goes with it.
- `powerups.gd`: PIT, backup car, helicopter and spikes, with their buttons. The front rammer and roadblock are in the menu as "Coming later" and are not built. While `power.slide` runs, the suspect is `loose`: collisions neither steer it nor hold it off the barriers. `KIT` at the top holds waiting times and damage, only the ones the player has unlocked in the menu (`Profile.has(id)`) get a button. `main.gd` only calls into it. After a PIT, `slide.gd` moves the suspect's car with real tyre forces; its barriers and `done` are in there too.
- `suspects.gd` (`Suspects`): the six star levels (car, speed, toughness, tricks, limits, pay) in `LEVELS`, the police report lines, and how the next suspect is picked. `main.gd` holds the chosen one in `wanted`, and a chase keeps the same suspect from start to end. After changing a number or the police car's handling, run `res://test/stars.tscn`, which lets the autopilot chase every level and prints who wins (`-- levels=1,2 runs=4`, and `powers` to let it use power-ups). To chase one yourself, add `-- star=5` or `-- joke`.
- `rules.gd` (`Rules`): the four ways to lose: police car wrecked, suspect out of sight, suspect over the state line, too much public damage. `over` says why. It counts nothing until `start()`, which only the menu game calls, so `main.tscn` alone never ends. Every chase, won or lost, ends in `finish()` in `menu.gd`; giving up from the pause screen ends in `abandon()` and pays nothing. `res://test/losing.tscn` loses a chase in each way and wins one (`-- pics` for screenshots).
- `report.gd`: the police report board that opens a chase. `border.gd`: the state line and the signs that count down to it.
- `car.gd`: loads one vehicle, its wheels, lights and suspension.
- Portrait and one thumb: the base size is 720x1280 and taller phones add height, so place things from the edges. `hud.gd` draws everything along the top, and `pause_box()` marks the free top right corner. `thumb.gd` is the floating stick: sideways steers, down brakes, down while turning slides. With `Settings.buttons` the touches go to `pads.gd` instead: left, right and slide buttons, without a brake, as the owner asked. Both give the same `thumb.steer` and `thumb.slide`. Keep the bottom quarter of the screen clear for them, and call `thumb.release()` whenever something takes the touch input away.
- In `_camera()`, `fov` is the width of the view. The vertical `cam.fov` is worked out from it, so all phones see the same lanes.
- `shaders/`: `road` (wet tarmac, lamp pools and reflections), `world` (walls, ground, buildings), `foliage`, `car` (paint that reflects passing buildings and lamps), `sky`, `puff` and `streak` (smoke and sparks), `beam`, `rotor` (the helicopter's blades), and `grade` (the single finishing pass: speed blur, sun rays, flare, film grade, PS1 filter). `street.gdshaderinc` is street-lamp light shared by roadside shaders. Do not use `TIME` in `sky`: it would rebuild the reflections every frame.
- Sun shadows reach 320 m, because the low sun at golden hour makes a shorter limit visible. Keep `directional_shadow_pancake_size` large. In this renderer, anything further than that towards the sun loses its shadow. Soft edges need shadow filter quality 4 or more.
- `menu/menu.gd`: extends `main.gd`, holds the car parked behind the menu, starts a chase and comes back when it ends. It overrides `_drive`, `_suspect`, `_collide`, `_camera`, `_input` and `_whom` in `main.gd`, `_strobe` in `gfx.gd`, and `update` and `fill` in `highway.gd`, so keep those names. `hud.visible` is false while parked.
- `menu/menu_ui.gd` draws the screens with the kit in `menu/signs.gd`. Read `menu/DESIGN.md` before changing how they look.
- `menu/settings.gd` (`Settings`): the player's settings in their own save file (thumb or buttons, steering, sensitivity, volumes), shown by `_build_settings()` in `menu_ui.gd`. A volume row appears when an audio bus called `Music` or `Sound` exists.
- `menu/profile.gd` (`Profile`): saved progress, what a chase pays in coins, and the list of cars and power-ups with their prices. Ask it `Profile.has("pit")`.
- The player's car is its own model, `hero`: Unit 27, an old car with a history. `tools/hero.py` holds that history (which panel came from where, dents, bullet holes, tape) and the paint of every skin (`LIVERY`); `cars.py` calls into it. The clean `police` model is for everybody else's police cars: backup and the spike strip unit.
- `Car.wear(skin, arrests)` dresses the player's car. It also paints the player's own arrests on the front doors and the boot, as strokes in fives with a star for every 25.
- After changing the player's car, run `python cars.py hero ../models`, then `python skins.py all ../models/skins`, import, and run `tools/thumbs.gd` for the menu pictures. Skins share the model and the `_mrm` map, so marks must stay in the same place on all of them.
- `tools/*.py`: generate every model and texture from scratch, and every sound from the real recordings in `tools/recordings/` (only the siren is synthetic, like a real one). Run them from inside `tools/`. Only CC0 recordings may be added there, because the repository is public; list each one in its `CREDITS.md`. Fonts must be under the Open Font License, with their copyright lines in the `OFL.txt` beside them. `sounds.py` needs ffmpeg and `pip install numpy scipy`. `music.py` writes the music in `music/` as notes and plays them with `band.py` on real instrument recordings (also CC0), which it downloads once, about 3 GB; it needs `pip install soundfile` too. Edit these and rerun them, do not paint over their output. `cars.py` needs `pip install bpy numpy pillow`, and is run as `python cars.py police ../models`. `helicopter.py` works the same way: `python helicopter.py ../models`.

Test: `& $godot --path highway-chase --headless --fixed-fps 60 res://test/drive.tscn` presses real keys, then lets an autopilot drive for 400 s. It ends with `FAILS: 0`. `res://test/powers.tscn` does the same for the power-ups (`-- only=pit,long` runs parts, `-- pics=pit` saves screenshots). `res://test/sound_tour.tscn` (without `--fixed-fps`) records a 38 s drive through every car sound to `user://sound_tour.wav`. `res://test/music_tour.tscn` records 90 s of menu, chase, win and loss to `user://music_tour.wav` the same way (`-- night` for the night tune). `res://test/smooth.tscn` measures stutter: in a window without `--fixed-fps` it times every picture from the menu into a chase with all power-ups, and lists the slow ones. `res://test/steering.tscn` tries both kinds of steering with drivers that react late, like people. `res://test/menu.tscn` taps through the whole menu on a throwaway save. `drive`, `menu` and `losing` take `-- pics` for screenshots when there is a window. User arguments after `--`: `demo` (autopilot, skips the menu), `everything` (all cars and power-ups unlocked, on a save of its own), `free` or `assisted` (steering, for this run), `look=0` (golden hour) or `1` (night), `retro`, `clean`, `shots=5,10` (saves screenshots to `user://`, needs `--fixed-fps`).

### Android test app

`tools/build_android.sh` builds both apps on Linux, such as a cloud thread, without GitHub Actions (the owner wants none). Its first lines say what it needs; `dl.google.com` is not needed, because Ubuntu's own packages have the signing tools. `export_presets.cfg` holds the two apps: the normal game, and "Chase Unlocked" with everything unlocked, which installs beside it. On Windows, export the same presets from the editor.

- The owner wants every new app to install over the last one. So sign with the same temporary test key every time (in the project's files under `android/signing-key`, never in Git), keep both package names, and raise `version/code` and `version/name` in both presets for each app you hand out. Before sending one, compare it with the last app: `apksigner verify --print-certs` and `aapt dump badging`.
- The feature `testbuild` shows frames per second and the automatic quality (5 is full, 1 is lowest) during a chase. Leave it out of a store release.
- To run the phone-only code on a PC, put `_custom_features="mobile,testbuild"` under `config_version` in a copy of `project.godot`. Do not commit that.
- `tools/icon.gd` makes the icon.

## Direction set by the owner

- Setting: an endless highway that bends gently left and right, with no sharp turns. What comes after it is open.
- Look: semi-real, with hints of Driver (PlayStation 1) in the colour palette, aesthetic and driving feel, modernised to feel like 2026.
- Golden hour and night only, in the game and the menu. No day look.
- Graphics are original. Do not use Kenney's Car Kit: it was already tried and rejected.
- No police officer or other characters, and nothing to customise one: show only cars.
- The police car is the main character. It should have character and a history, not look like a clean video game car.
- Portrait, played with one hand. The button controls are an extra choice.
- Free steering is the default, and assisted steering stays as a setting.
- Real recorded car sounds. The owner dislikes synthetic ones.
- All four ways to lose are in on purpose, to test how each one feels.
- No GitHub Actions or other CI. Run the tests yourself before a pull request.
- Every new test app installs over the last one, with the same signature (see "Android test app").

## Layout

- `highway-chase/`: the game. Its other guides are `menu/DESIGN.md` (how the menu looks) and `tools/recordings/CREDITS.md` (where the sounds come from).
- `Police Chase feature wish list.md`: a copy of the owner's wish list. The live one is kept outside this repository, so new ideas go there and not in this file.

The engine and addon are inside `Godot_v4.7.2-stable_win64/`, which Git ignores, so it exists only in the main folder on the owner's PC, not in worktrees or cloud threads:

- `Godot_v4.7.2-stable_win64.exe` is the editor. The `_console.exe` beside it is the same engine with terminal output, so use it for every scripted command.
- `agent-tools-source/` is a git clone of the third-party Godot Agent Tools addon (v0.3.1, upstream `BlakeBukowsky/GodotAgentTools`). It contains its own `project.godot`, which is the addon's development project and **not the game**. Do not build the game in there.
- `agent-tools-store/` is a package manager's content-addressed cache. Never edit it, and exclude it from searches (about 3,000 hashed files).

## Git and parallel work

The top folder is a Git repository with `main` as its branch. Its remote `origin` is https://github.com/alialyami90/PopoGame, which is **public** for now: anything pushed can be seen and copied by anyone, so never commit keys, real email addresses or private notes. The owner will make it private later; do not change its visibility yourself. Commits use the owner's GitHub no-reply address. It is already set on the owner's PC; in a new clone, copy it from an earlier commit (`git log --format='%an <%ae>'`) into `git config user.name` and `user.email` before the first commit.

### In a cloud thread

Work on the thread's own branch, merge `main` into it, run the tests, push the branch and open a pull request. The owner approves each merge, so do not push to `main` yourself.

### On the owner's PC

Several threads may work on this PC at once, so each one that changes files uses its own branch in its own worktree. Two threads editing the main folder directly would overwrite each other and mix their commits.

```powershell
git worktree add .claude/worktrees/<topic> -b <topic> main   # start, from the main folder
git worktree list                                            # see who is working where
git worktree remove .claude/worktrees/<topic>                # finish, after merging
```

- Run `--headless --import` once in a new worktree, because the `.godot/` cache is not shared.
- Commit Godot's `*.import` and `*.uid` files with the files they belong to.
- To deliver, commit on your branch, merge `main` into it, and check that the game still runs. Then run `git merge --ff-only <topic>` and `git push origin main` in the main folder. Run `git pull --ff-only` there first, because cloud threads may have added work on GitHub. Stop and ask if the main folder has uncommitted changes that are not yours.
- Stage files by name instead of `git add -A` in the main folder, where another thread may have unfinished files.
- Scenes (`.tscn`) and `project.godot` merge badly. Give each thread its own scenes and scripts, and let only one thread at a time change a shared scene or the project settings.

## Commands

PowerShell, from this folder or any worktree of it. `<project>` is the folder that holds the game's `project.godot`.

```powershell
$main = Split-Path (git rev-parse --path-format=absolute --git-common-dir)   # the main folder, even from a worktree
$godot = Join-Path $main "Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"

& $godot --path <project> --editor                     # open the editor
& $godot --path <project>                              # run the game
& $godot --path <project> --scene res://some.tscn      # run one scene
& $godot --path <project> --headless --import          # import assets (needed after a fresh checkout and after every pull)
& $godot --path <project> --headless --check-only --script res://some.gd   # parse-check one script
& $godot --path <project> --headless --quit-after 120  # smoke run, exits after 120 frames
& $godot --path <project> --headless --export-debug "<preset>" <output>    # needs an export preset
```

`--headless` uses a dummy renderer, so it cannot produce screenshots. Visual checks need a real window. Ask the owner before opening one on the PC, because it can pop up over a game they are playing.

On Linux, such as a cloud thread, download `Godot_v4.7.2-stable_linux.x86_64.zip` from the `4.7.2-stable` release of `godotengine/godot-builds` on GitHub. The same arguments work. Import first. For screenshots, put `xvfb-run -a -s "-screen 0 800x1400x24"` in front and leave out `--headless`; it draws slowly without a graphics card, so the frame rate there says nothing about a phone.

iOS export needs macOS with Xcode, so it cannot be done from the owner's Windows PC or a cloud thread. Android can, from both.

The game's own test is described above. No test framework or linter is set up. The addon's `test_run` tool detects GUT or GdUnit4 if one is installed.

## Editing Godot files through Agent Tools

Prefer the addon's MCP tools to hand-editing `.tscn`, `.tres` or `project.godot`. They write through Godot's own APIs, which keeps UIDs, sub-resource ids and signal connections valid.

To use it in the game project:

1. Copy `agent-tools-source/addons/agent_tools` into `<project>/addons/` and enable it in Project Settings > Plugins.
2. Copy `agent-tools-source/.mcp.json` to the root of `<project>` (it runs `npx -y godot-agent-tools-mcp`, so Node 18+ is required), then restart Claude Code.
3. Keep the editor open on the project. Its Output panel should show `[agent_tools] listening on 127.0.0.1:9920`.

How it fits together: Claude Code talks MCP over stdio to the Node shim (`mcp/server.mjs`), which forwards each call as line-delimited JSON over TCP to the plugin running inside the editor. `registry.gd` dispatches it to a module in `tools/`. MCP names use underscores (`scene_add_node`) and map to dotted methods (`scene.add_node`).

Things that catch people out:

- With several editors open, each takes the next free port from 9920 to 9929, and calls go to the most recently started one. Use `session_list` and `session_activate` to choose.
- While enabled, the plugin adds an `_MCPGameBridge` autoload to `project.godot` and removes it when disabled. It is not game code.
- `run_scene_headless` does take screenshots, by briefly opening an offscreen window. They default to 320x240, so pass `resolution` when judging graphics.
- `refs_validate_project` is the quickest whole-project check after moving or renaming files.
- Every call to one tool module returning `null` means a parse error in that `.gd` file, not a logic bug.

## Changing the addon itself

Only needed if the addon has a bug. Read `agent-tools-source/CONTRIBUTING.md` first. A new tool takes three edits: the function in `tools/`, a dispatch line in `registry.gd`, and a schema in `mcp/server.mjs`. Afterwards toggle the plugin off and on, and restart the MCP connection. `.mcp.json` runs the published npm shim, so local `server.mjs` edits only take effect if the config points at that file with `node`.

Its tests need an editor open on `agent-tools-source` with the plugin enabled and listening on port 9920. Each file is a separate script, run from that folder:

```powershell
node tests/smoke.mjs             # baseline tools
node tests/run_enhancements.mjs  # run_scene_headless
node tests/v030_tools.mjs        # v0.3 tools
node tests/live_bridge.mjs       # needs a running game (F5)
node tests/test_gut.mjs          # needs addons/gut installed
```

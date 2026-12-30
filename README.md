# SurfyLite

A compact first-person surf game made with Godot 4.8. One long course, eight sections, thirteen open curved surf faces, a walk-off start platform, and very small UI.

## Play

Run **`build/SurfyLite.exe`** (Windows 64-bit, single file, no Godot installation needed).

The build is locally produced and unsigned, so Windows SmartScreen may show its standard "unknown publisher" prompt.

### Controls

| Input | Action |
|---|---|
| **W / A / S / D** | Walk around the start platform (invisible walls stop you at the left, right and back edges) |
| **W** | Walk forward off the open front edge to begin the run and drop toward the first ramp |
| **A / D** | On a surf face: lean into the left (blue, A) or right (orange, D) wall |
| **A / D + Mouse** | In the air: steer and flick to line up the next offset landing face |
| **Mouse** | Look / steer; there is no in-game sensitivity control, so mouse input follows your OS pointer setting through one fixed internal scale |
| **Enter** | Activate the focused button (START, RUN AGAIN, MENU) |
| **F11** | Toggle fullscreen |

There is **no pause menu**, **no R reset key**, **no sensitivity slider**, and **no debug overlay**. Alt+F4 or the window close button exits.

## UI

- **Title screen:** the wordmark `SurfyLite` and a single **START** button. No directions, controls, cards or settings are shown there. The deck's painted walk-forward text is hidden on the title screen.
- **During a run:** one compact dark rectangle in the top-left corner, roughly half the size of the earlier HUD. It contains the SurfyLite label, section counter, speed, run clock, section name, best time, and a short hint line. There is no crosshair, no centred timer, no top-right card, no bottom hint pill, and no controls footer.
- **Finish:** the same rectangle switches to the finish view (`LINE CLEARED`, final time, personal best, **RUN AGAIN**, **MENU**). There is no large centre overlay.
- **Removed:** pause screen, resume/restart buttons in a pause menu, sensitivity slider, R-key reset, F3 debug overlay, and the crosshair.

## How the course works

- **Start platform:** a flat, open-fronted deck (920 × 1,040 units) sits about 190 units above the first ramp's lane. The player spawns standing in the middle with speed 0 and the clock at `00:00.00`.
  - WASD walks at up to 250 u/s on the deck.
  - Invisible collision walls sit just outside the left, right and back edges so you cannot fall off those sides while walking around. The front edge has no wall and is marked by a bright strip.
  - The clock starts only on the first tick after you walk off the front edge. The fall toward the first orange ramp is the initial transition and is not a scaled gap.
  - After any failed run, you return to this platform and walk off again; the clock keeps running across resets.
- **Surf faces:** every face is rolled 50° from horizontal and bent along the direction of travel, so its normal has `n.y` at most `cos(50°) ≈ 0.643` (below the 0.7 walkable threshold) even on the upturned kicker. There is no friction on a face.
  - Each face is a smooth **down-slope → valley → up-kicker** sheet: 1,025–1,500 units long and 384–400 units wide.
  - The descending part is 8–9.5° and roughly 600–850 units long; a 185–220 unit bend leads into a 150–180 unit kicker at 15–16° upward.
  - There are **no side rails, curbs, guard walls or invisible walls on any surf face**. Release the wall key, press the wrong key, or drift over an edge and gravity takes you off.
- **Surf movement:**
  - Gravity is 800 u/s² and is clipped against the face into a slide. Collision clipping removes only the component pointing into the face; it never adds energy.
  - Air acceleration has a 30 u/s wish-speed budget, but the acceleration step uses the full 250 u/s wish speed. Turning the view while holding A/D refills that room and builds speed.
  - Holding into the wall keeps you attached down the descent and feeds momentum; the kicker turns forward speed into launch height. Landing lower on a catch face leaves less ramp to rebuild speed before the next kicker.
- **5× gaps:** every ramp-to-ramp gap is five times the previous build: **1,840 units** normally, **2,000 units** on two transfers and **2,400 units** at Wide Crossing. Each next face is shifted **50–80 units sideways** (`gap_x`), alternating size and side to keep landing lines varied.
- **Launch boost bands:** two bright strips across each kicker mark a boost zone. Passing it channels the exit along the kicker's forward tangent and raises a slow launch to at least **1,500 u/s**; arriving faster keeps extra speed up to the **1,600 u/s** cap. The channel removes sideways drift from the exit so the 5× flights stay predictable; air-steering to the offset landing face is the hard part.
- **Miss reset:** if you fall off a face, or fall under the target segment, there is no way back. Once you are below the target segment's doom height (below its lowest edge by 90 units), the game waits exactly **1 second** of continued falling, then resets you to the **initial start platform**. You do not respawn on the next segment. The run clock keeps running. Because the reset only starts once no landing is physically possible, valid 1–2 second gap flights are never cut short.
- **Sky, course, walls and collision:** faces are concave triangle meshes (`ConcavePolygonShape3D`, front faces only) so you fall cleanly past undersides. No floor snapping, slope handling, or Godot character-controller shortcuts are used. The simulation runs at a fixed 100 Hz.
- **Camera pitch** only aims the view; looking up does not add upward velocity. Launch arcs come from the curved kicker and the boost band.

## Course

| Section | Ramps | Idea |
|---|---|---|
| 01 First Drop | D | Walk off the platform, drop onto the orange wall and hold D |
| 02 Other Hand | A | 1,840-unit gap, mirror onto the blue wall |
| 03 Long Line | D | Longer 1,500-unit face, 1,840 gap |
| 04 Cross Over | D → A | 2,000-unit gap then 1,840 |
| 05 Back Across | A → D | 2,000-unit gap then 1,840 |
| 06 Wide Crossing | D → A | 2,400-unit gap, the longest flight on the course |
| 07 Cascades | D → A → D | Three faces, two 1,840-unit gaps |
| 08 Finish Line | A | Final face; ride the boost band into the finish basin and gate |

## Project layout

```
project.godot                 Godot 4.8 project (name SurfyLite), 100 Hz physics, Compatibility renderer
export_presets.cfg            Windows x86_64 single-file release preset -> build/SurfyLite.exe
scenes/main.tscn              Minimal scene: one Node3D running scripts/game.gd
scripts/
  surf_motor.gd               Pure accelerate / friction / clip / wish rules
  player.gd                   First-person capsule, custom surf collision loop, mouse look, launch boosts
  course_data.gd              Course layout, curved profiles, gaps, boosts, doom heights, start platform, finish
  course_builder.gd           Start deck + invisible side/back walls, curved faces, boost bands/pads, finish basin, sea/sky
  boost_pad.gd                Area3D launch band that channels + raises exit speed at a kicker lip
  game.gd                     Title/run/finish flow, platform start, clock, target tracking, 1s miss reset, best time
  hud.gd                      Title (name + START) and the single compact left-side info/finish panel
tests/
  test_motor.gd               Pure movement-rule checks
  autoplay_test.gd            Surf bot: wall key on faces + air-strafe in gaps (0 misses expected)
                              --hold-only diagnostic: never air-steers (2 misses expected, still finishes)
  game_flow_test.gd           Start -> WASD platform walk/invisible walls -> walk-off -> fall 1s reset to platform -> finish/replay/menu
  input_route_test.gd         Real Enter/W/D/mouse routing; Esc does not pause
  visual_capture.gd           Non-headless screenshot smoke test
build/
  SurfyLite.exe               Playable single-file Windows build
  shots/                      Reference screenshots from visual_capture.gd (menu, start_platform, play, play_wide, finish_approach, finish)
```

Best time is stored in `user://surfylite.cfg` (on Windows: `%APPDATA%\Godot\app_userdata\SurfyLite\surfylite.cfg`). Mouse sensitivity is not stored because it is not adjustable in-game.

## Run from source

Godot 4.8 stable (standard build, not .NET) is required.

```powershell
# Open in the editor
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64.exe' --path .

# Pure movement rules
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --fixed-fps 100 --path . -s res://tests/test_motor.gd

# Surf bot (wall key on faces, air-strafe toward offset faces): zero misses expected
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --fixed-fps 100 --path . -s res://tests/autoplay_test.gd

# Diagnostic hold-only bot (no air steering; expected: 2 misses, still finishes)
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --fixed-fps 100 --path . -s res://tests/autoplay_test.gd -- --hold-only

# Full flow through the real scene + SurfyLite UI
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --fixed-fps 100 --path . -s res://tests/game_flow_test.gd

# Real input routing (Enter, mouse look, W, D; Esc does not pause)
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --fixed-fps 100 --path . -s res://tests/input_route_test.gd

# Screenshot smoke test (needs a display, not --headless)
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --path . --resolution 1280x720 -s res://tests/visual_capture.gd
```

## Rebuild the executable

Windows export templates for 4.8 are installed in this environment.

```powershell
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --path . --import
& 'D:\Home\Documents\03_Development\Tools\Godot 4.8\Godot_v4.8-stable_win64_console.exe' --headless --path . --export-release 'Windows Desktop' 'build/SurfyLite.exe'
```

The preset embeds the PCK and excludes `tests/` and `build/`, so `build/SurfyLite.exe` is the only file needed to play.

## Tuning notes

- **Course:** `scripts/course_data.gd` holds widths, lengths, pitches, bend/kicker lengths, gaps, drops, sideways offsets, launch speeds, doom heights and the start platform constants (`PLATFORM_*`).
  - `gap_z`: 1,840 / 2,000 / 2,400 units (5× the previous gaps; ramp-to-ramp only).
  - `gap_drop`: 250 / 230 / 390 for those three gap sizes.
  - `gap_x`: 50–80 units; the sign currently puts each next face under the natural exit lane of the previous wall.
  - `boost`: 1,500 minimum launch speed at each kicker; global speed cap is 1,600 in `surf_motor.gd`.
  - `FALL_RESET_SECONDS = 1.0`; `doom_y` per ramp is computed as `lip.y − (width/2)·|sin(roll)| − 90`.
  - `LEAD_IN = 240`: hidden lead-in of each catch face so its surface starts before the flight path reaches it.
- **Start deck:** the invisible side/back walls are collision-only boxes in `course_builder.gd`'s `_build_start_platform`. The platform's front edge is intentionally left open. The deck's floor `WALK FORWARD` label is hidden while the title screen is visible.
- **UI:** `scripts/hud.gd` contains the title overlay and the single left panel. Font sizes and panel width (246 px) are intentionally compact; the finish view swaps content inside the same panel.
- **Launch bands:** built by `_build_boost_band` / `_build_across_ribbon` in `course_builder.gd`; `boost_pad.gd` calls `Player.apply_launch_boost(min_speed, id, launch_dir)`, which sets speed along the kicker tangent (at least 1,500, up to 1,600) and is consumed once per life.
- **Visuals:** all generated in code with one procedural 128×128 tile texture, flat-colour/emissive materials and `Label3D` signage (plus the app icon). No external art.

## Scope

Single-player, one course, Windows x64. No enemies, weapons, multiplayer, pause menu, sensitivity settings, R reset key, level editor, controller support or additional maps.

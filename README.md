# Stack to Space

Build a tower of illustrated square Skyport floors. The crane swings like a pendulum and releases each floor from its current position. Tap, click, or press Space to release one intact floor. A floor earns a point once it settles on the tower. Even a short stack can topple when its center of gravity moves past the edge that supports it. Esc pauses or goes back.

The camera pulls back as the tower topples, then frames the ground and holds on the impact before showing the results. A tall collapse cuts past the long stretch of sky to the final descent.

Journey to Space changes scenery from Skyport City to the upper atmosphere, planets, and nebula. Classic remains in the city. Daily Challenge chooses the day's approach sequence from a UTC date seed. Bests and settings live in `user://stack_to_space.cfg`.

## Difficulty

Choose Easy, Medium, or Hard on the main menu before starting any mode. The game saves your selection and keeps separate bests for each difficulty. Bests from earlier versions count toward Easy.

- **Easy** checks the center of gravity of the top three floors over their supports.
- **Medium** checks every joint, including off-screen joints. The closest 18 floors contribute their full load, and more distant floors contribute a reduced share. A weak joint continues to take on load as the tower grows.
- **Hard** also checks the full weight and center of gravity above each joint. Narrow overlaps and tilted joints concentrate load. An early offset can eventually topple the structure even if the recent floors land cleanly.

On Medium and Hard, the tower leans toward the most stressed joint. Impacts make the tower flex in that direction and settle, even when the newest floors are centered. The HUD shows the remaining stability and identifies the supporting floor as failure approaches. All feedback follows the settled floor positions and landing impacts. Continue restores the last accepted stack.

## Run

1. Open `project.godot` in the standard Godot 4.7.2 editor.
2. Press **F5** to play.

After editor import, run the accelerated smoke checks with:

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd --quit-after 30000
```

## Art and audio

- The six illustrated floor designs are in `art/skyport_floors.png`. They share the same physical size and behavior. `art/floor_art.gd` maps the atlas cells.
- The crane and dock are drawn by `art/crane_art.gd`. Zone scenery lives in `art/backdrop.gd`, `art/celestial.gd`, and `shaders/sky.gdshader`.
- Add `tap.wav`, `land.wav`, `perfect.wav`, `game_over.wav`, or `music.ogg` to `audio/` to replace the placeholder sounds.

## Expo phone preview and Android builds

Use the companion app in `expo-app/` to preview on an Android phone with Expo Go or build an installable APK with Expo EAS. The [Expo setup](expo-app/README.md) covers the game export, preview server, and build profile.

## Export a debug APK

The Android preset targets portrait under package `com.yourname.stacktospace`, with minimum SDK 24 and target SDK 36.

1. Install OpenJDK 17, Android SDK Platform 36, Build-Tools 36.1.0, Platform-Tools, and the Android command-line tools. Set the Java and Android SDK paths under **Editor Settings → Export → Android**.
2. Install the matching Godot export templates under **Editor → Manage Export Templates**. Use **Project → Install Android Build Template** to add the Gradle project.
3. Create a `build` folder. Choose **Project → Export → Android → Export Project**, enable **Export With Debug**, and save the APK there.

```sh
godot --headless --path . --export-debug Android build/stack-to-space-debug.apk
adb install -r build/stack-to-space-debug.apk
```

<details>
<summary>ImageGen prompt for the floor atlas</summary>

Generated using built-in ImageGen.

> Generate one original transparent PNG sprite atlas for a portrait game called Stack to Space (no text in image). Landscape 3:2 ratio, EXACTLY six separate building-floor tiles in a regular 3 columns × 2 rows grid, centered at (1/6,1/4), (1/2,1/4), (5/6,1/4), and the three matching x coordinates at y=3/4. Each tile is a single stackable building story, roughly 1.45 times wider than tall with wide straight level top lintel and straight level bottom sill, straight sides, fills about 86% of cell width, each isolated on real alpha transparency, generous clear gutters, no overlapping objects. Orthographic elevation directly front-on, no visible side walls, designed to concatenate vertically with NO gap, large silhouette, detail legible at 150 pixels wide. Original whimsical 2.5D hand-painted storybook arcade art, rich embossed materials, warm highlights from upper left, soft occlusion, broad chunky readable forms; shapes rendered with polished painterly shading and slight texture. Concept is an airborne retro observatory built from mismatched salvaged modules. Top row: (1) jade-painted steel workshop with brass beams and cream porthole with turquoise glass, (2) apricot/orange ceramic greenhouse with an arched deep-teal paned window and integrated subtle ivy, (3) cobalt glazed-brick astronomy library with copper ribbing and two small amber-lit rectangular windows. Bottom row: (4) creamy sandstone clockwork observatory with a large four-point-star grille and burnt umber bands, (5) burgundy riveted airship engine workshop with a broad squarish green-glass window, (6) sage and brass art-deco lantern room with a distinctive three-part teal bay window. All tile corners square-ish with gentle bevels. Every story a large opaque rectangle with flush edge-to-edge top and bottom beams. Make all six unique and harmonious with no empty holes except the surrounding real transparent alpha. No characters, no lettering, no numbers, no drop shadow extending away from tiles, no cables, no isolated accessories, no horizon, no mockup, no backgrounds or floor plane.

</details>

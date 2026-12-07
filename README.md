# 2D Pixel Parallax: 6 Layers + 3 Production Fixes

![Preview](preview.jpg)

**Live Interactive WebGL2 Demo:** https://dominonotesexpert.github.io/pixel-parallax-6-layers-3-fixes/

A production-ready 6-layer 2D pixel parallax setup (Godot 4 + standalone zero-dependency WebGL2 HTML5 sandbox) fixing the three bugs that break standard parallax tutorials in real platformers:

1. **Integer Texel-Snapped Scroll**: Rounds horizontal and vertical scroll offsets to whole virtual pixels (`480x270`) so diagonal mountain ridges never crawl or shimmer during slow movement.
2. **Screen-Space Sky-Row Atmospheric Perspective (`SCREEN_UV.y`)**: Samples a 1xH vertical color LUT extracted from the actual sky background using virtual screen height instead of layer-local `UV.y`, so distant peaks never change color when the player jumps.
3. **16-Bit Palette Preservation + Depth-Scaled Zoom**: Steps atmospheric blend weights into 12 levels, quantizes blended RGB into 24 steps (no muddy gray fog), and scales layers by `1.0 + (cam_zoom - 1.0) * scroll_factor` during camera zoom.

## Quick Start

### Browser (Zero Setup)
Open the [Live Demo](https://dominonotesexpert.github.io/pixel-parallax-6-layers-3-fixes/) or double-click `demo/parallax_6layers_lab.html` locally.
- Switch Haze between **OFF / Naive Gray Fog / BUG Layer UV.y / FIXED Screen-UV Palette** and press **Space** to jump.

### Godot 4.x
1. Open `godot_project/project.godot` in Godot 4.
2. Run `main.tscn` (`F5`).
3. Controls: `1`-`5` toggle layers & fixes, `Space` jump, `Left`/`Right` pan speed, `Z`/`X` camera zoom.

## Key Files
- `godot_project/shaders/pixel_parallax_layer.gdshader` — core 6-layer + 3-fix shader
- `godot_project/main.gd` — interactive Godot 4 scene controller
- `demo/parallax_6layers_lab.html` — self-contained WebGL2 lab (also served at `index.html`)

## License
MIT License

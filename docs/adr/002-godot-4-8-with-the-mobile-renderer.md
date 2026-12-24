# ADR 002: Godot 4.8 with the Mobile Renderer

## Status

Accepted

## Date

2026-12-24

## Context

Orbital Salvage is a 3D physics packing puzzle for Android phones, showing one hold and a few dozen simple objects. The first requirements asked for "Godot 4.3+", which is several versions old and does not name one version to build with.

Options considered: Godot 4.8 (released 10 December 2026), Godot 4.7.2 (August 2026), and Unity. For rendering, Godot offers Forward+, Mobile and Compatibility.

## Decision

Build with Godot 4.8 stable, and use the same version for the editor and the export templates. Use the Mobile renderer. Leave occlusion culling and dynamic resolution off until profiling on a phone shows a need.

If a tool the project depends on does not work on 4.8, fall back to 4.7.2 before Stage 1 is built, and record that in a new ADR.

## Rationale

- **Godot suits the scope:** The game is one platform and one small scene. The Unity comparisons found were mostly blogs that disagreed, and favoured Unity mainly for heavy 3D.
- **4.8 over 4.7.2:** Its editor can download and set up the Android tools. Starting on it also avoids an early upgrade.
- **Mobile renderer:** Godot's docs recommend it for newer mobile devices. It falls back to Compatibility when the phone has no Vulkan support.
- **No culling:** An open box seen from outside hides little, so there is little to gain.

## Consequences

- **New release risk:** 4.8 is two weeks old, so early bugs are possible. Take 4.8.x maintenance releases after re-running the tests.
- **Test tool gap:** GUT, the planned test tool, lists support only up to Godot 4.7. It must be checked on 4.8 first.
- **Deliberate upgrades:** Moving to 4.9 or later needs its own decision.
- **Older phones:** The Compatibility fallback may look different, and is untested.

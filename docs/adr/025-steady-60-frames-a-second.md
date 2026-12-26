# ADR 025: A Steady 60 Frames a Second on Android

## Status

Accepted

## Date

2026-12-26

## Context

The test phone can show up to 120 frames a second. Godot's default frame pacing on Android (called Swappy) picks a speed by itself. In a test app for ship effects, it dropped to about 51 frames a second and stayed slow, even though drawing took only 13 ms of each frame. The user asked for a limit of 60.

## Decision

- **A limit of 60:** `run/max_fps.android=60` in `project.godot`. It applies only on Android.
- **No automatic slowing down:** `window/frame_pacing/android/swappy_mode=0`, so the pacing follows that limit instead of choosing its own.

## Rationale

- **Steady beats fast:** A constant 60 looks smoother than a speed that jumps about, and gives the phone less work.
- **Seen to work in the test app:** It held 60 with both settings on.

## Consequences

- **Less smooth than the phone could manage:** Quick scenes that used to pass 100 frames a second now stop at 60.
- **Measured in the main game:** On 2026-12-26 the test phone held 60 on the title, the ship and in Dump 1. In about ten minutes of running, it never reported slowing down for heat.
- **Still unknown:** A long session of play and slower phones have not been measured.

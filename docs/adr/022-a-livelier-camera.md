# ADR 022: A Livelier Camera and a Moment of Slow Time

## Status

Accepted

## Date

2026-12-25

## Context

ADR 016 (tap and look-around controls) set how one finger taps and turns the view. It says nothing about the camera moving by itself. The show-off version should feel lively, but a camera that moves on its own could spoil taps or make people feel sick.

## Decision

- **Opening swoop:** The view swoops down to the hold for just under one second, and finishes before the pile can be tapped.
- **Glide:** After a drag, the view glides on for a moment. Touching the screen stops it at once.
- **Breathing:** After a few seconds without a touch, the view sways very gently.
- **Big blasts:** Time slows almost to a stop for less than a tenth of a second. The whole game slows down together, so the physics steps stay the same size.
- **Switching it off:** The shake switch in the settings turns off the shaking, the zoom kick and the blur of a big blast. The slow moment stays.
- **Unchanged:** The tap, drag, one-finger and dull-piece rules in ADR 016 still hold.

## Rationale

- **Weight:** A short pause makes a big blast feel heavy without changing the rules.
- **Safe taps:** Nothing moves by itself while a finger is choosing a group.

## Consequences

- **Tuning:** The exact times are in `game/play/view_camera.gd` and `game/play/effects.gd`, and can change without a new record.
- **To watch:** If anyone feels queasy, remove the breathing first.

# ADR 009: Touch Controls and Camera

## Status

Superseded by ADR-016

## Date

2026-12-24

## Context

Turning objects in 3D on a touchscreen was the main risk in Stage 1. The options were turning with two buttons or swiping the piece. The user tried the button version on a Samsung Galaxy S25 and passed it.

## Decision

- **Move:** Drag on the hold to slide the piece. It follows one finger and stays inside the hold.
- **Turn:** Two buttons turn the piece in 90° steps. Spin turns it flat, and Tip rolls its top away from the current camera view.
- **Drop:** Only the Drop button releases a piece.
- **Camera:** Swipe beside the hold to step between four side views. A button switches to a top view.
- **Back gesture:** Android's back gesture does not close the game.

## Rationale

- **Buttons over swiping:** They give exact turns and cannot be confused with moving the piece or the camera.
- **Fixed views:** Four views keep "away from the camera" clear, so Tip is predictable.
- **Back gesture off:** View swipes start near the screen edge, where a stray back gesture would end the run.

## Consequences

- **Evidence is thin:** One person passed the controls, without reporting exact numbers. Check them again with new players in the step 7 playtest.
- **Swiping to turn:** This remains the fallback if new players find the buttons fiddly.
- **Leaving the game:** Players use the home gesture until there is a menu.

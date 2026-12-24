# ADR 003: Built-In Jolt Physics on Godot's Fixed Tick

## Status

Accepted

## Date

2026-12-24

## Context

The game depends on a hold full of irregular objects that settle quickly, stay still, and fall correctly when a layer is crushed. Godot's docs warn that stable stacking is difficult for any physics engine, and that raising the tick rate may be too slow on mobile.

Options considered: Godot's built-in Jolt, the separate Godot Jolt extension, and the older Godot Physics engine. The first requirements also described a custom timestep accumulator.

## Decision

Use the built-in Jolt engine, set explicitly as `Jolt Physics` in Project Settings. Run at 60 ticks per second on Godot's own fixed tick, with built-in physics interpolation turned on.

Follow these rules in all physics code:

- **Held piece:** Move it by code, outside the simulation, until it is dropped.
- **Removing objects:** Wake every object touching one before removing it.
- **Shapes:** Use one to three convex shapes per object, and never scale a physics body.
- **Impact strength:** Work it out from the change in speed, not from reported contact forces.
- **Repeatability:** Never rely on the same moves settling the same way twice.

## Rationale

- **Jolt over Godot Physics:** The docs describe it as generally faster and more reliable, and suggest it for unstable stacks.
- **Built-in over the extension:** The extension is in maintenance mode.
- **Set explicitly:** The `DEFAULT` value still means the older engine, so relying on it could silently pick the wrong one.
- **Godot's own tick:** It already provides a fixed step, a limit on catch-up steps, and interpolation.
- **Impact strength:** Jolt's contact forces are estimates when an object touches several others, which is normal in a packed hold.
- **Waking first:** A developer has reported sleeping stacks hanging in mid-air after their support was deleted.

## Consequences

- **Unproven on a phone:** A full hold must be tested on a real device during Stage 1. If it is unstable or slow, change object shapes, solver settings or hold size before raising the tick rate.
- **Replays:** Any future replay must record positions instead of re-running the physics.
- **Tests:** Physics tests must check for acceptable outcomes, such as "everything settled", instead of exact positions.

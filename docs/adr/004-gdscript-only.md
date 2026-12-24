# ADR 004: GDScript Only

## Status

Accepted

## Date

2026-12-24

## Context

The first requirements left the language open between GDScript and C#. The game targets Android only, and its heaviest work, the physics, runs inside the engine whichever language is used.

## Decision

Write all game code in GDScript, with static types on variables, parameters and return values. Do not add C# or native extensions without a new ADR.

## Rationale

- **Android support:** Godot 4.8's docs still describe C# on Android as experimental.
- **Simpler setup:** The standard Godot editor is enough. C# would need the .NET build of Godot and .NET 10.
- **Fast enough to start:** The game rules are small and run only after the pile settles.
- **Static types:** They catch mistakes earlier and make the code easier to follow.

## Consequences

- **Possible slow spot:** Measuring how full each layer is runs many checks in script. Spread the work over several frames first. If it is still too slow, a native extension would need its own ADR.
- **Testing:** The test tool only needs to support GDScript.

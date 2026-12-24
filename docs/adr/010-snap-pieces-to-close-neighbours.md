# ADR 010: Snap Pieces to Close Neighbours

## Status

Superseded by ADR-015

## Date

2026-12-24

## Context

This adds to ADR 009 (touch controls and camera), which still stands. In the first packing test on a phone, the user found it hard to place pieces close together, and no layer got more than 55% full. Small gaps left by a fingertip waste space that the player meant to use.

Options considered: snapping while dragging, snapping when the finger lifts, or a fixed grid.

## Decision

When the player lifts a finger or turns a piece, slide it flush against the nearest wall or object on each axis, if one is within 0.35 m *(tune)*. Look for neighbours at the height where the piece would land. Snapping never drops a piece.

## Rationale

- **On lift, not while dragging:** The piece keeps following the finger exactly, so it never feels sticky.
- **At landing height:** This is where the gap would be, and the landing outline shows the result before the drop.
- **No grid:** Junk comes in uneven sizes and can land at an angle, so fixed positions would leave gaps.

## Consequences

- **Skill moves elsewhere:** Players choose the spot and the turn, and no longer need a steady finger.
- **Small gaps on purpose:** A player who wants a gap of less than 0.35 m cannot leave one.
- **Tilted neighbours:** A piece touches a tilted object at one point, so some gap remains.

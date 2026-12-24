# ADR 006: Rename the Game to Collapse Point

## Status

Superseded by ADR-019

## Date

2026-12-24

## Context

The name Orbital Salvage described the original tower-stacking design. The game is now a 3D packing puzzle in which full layers are crushed and the junk above tumbles down, sometimes setting off a chain.

A search for the new name found no game with exactly that title. Official trademark databases were not searched.

## Decision

Call the game Collapse Point in the project, its documents and its GitHub repository. Use the new name in the Android package name when one is chosen.

Leave the archived version 1.1 requirements and earlier ADRs as they were written.

## Rationale

- **Fits the game:** The name describes the chain-crush moment, which is the main payoff.
- **Early is cheap:** Nothing has been released, and an Android package name cannot change once the game is on Google Play.

## Consequences

- **Trademark risk:** The US mark COLLAPSE! is reported to cover game software. Check its status, and search the official databases, before release.
- **Similar title:** Point of Collapse is an upcoming role-playing game on Steam, so players may confuse the two.
- **Store title:** "Collapse Point: Orbital Salvage" is a suggestion that would help tell them apart. It is not decided.
- **Old name in records:** ADRs 001 and 002 still say Orbital Salvage.

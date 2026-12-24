# ADR 007: Android Development Export

## Status

Accepted

## Date

2026-12-24

## Context

Stage 1 must be judged on a real phone, so the project needs an installable development build. The game also vibrates the phone, which needs an Android permission. ADR 005 (GUT for automated game tests) requires test code to be left out of app builds.

Options considered: Godot's ready-made Android template, or a custom Gradle build.

## Decision

Keep one export preset, `Android Development`, in `export_presets.cfg`:

- **Build type:** Use Godot's ready-made template without Gradle, for 64-bit ARM phones only.
- **Signing:** Use Godot's automatic debug key. Keep every key and password out of the repository.
- **Permissions:** Request Vibrate and nothing else.
- **Contents:** Leave out `addons/gut`, `tests`, `docs` and `working-docs`.
- **App identifier:** Use the placeholder `com.example.collapsepoint`.

## Rationale

- **Ready-made template:** The game has no Android plugins, so Gradle would only add setup and build time.
- **64-bit ARM only:** This covers current phones and keeps the file small.
- **Placeholder identifier:** A published identifier can never change, so it should be chosen with the release setup.

## Consequences

- **Release is not covered:** Release signing, the AAB file, the final identifier and Play Store rules need a new ADR.
- **Local setup:** Each machine that builds the app needs Godot 4.8 export templates and the Android tools.
- **Older or emulated devices:** 32-bit phones and x86 emulators cannot run this build.

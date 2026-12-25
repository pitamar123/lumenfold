# LUMENFOLD

> **Bend light. Awaken glass.**  
> An offline-first optical light-bending spatial puzzle & kinetic Light Loom for Android.

[![Build & Verify Android APK](https://github.com/pitamar123/lumenfold/actions/workflows/ci.yml/badge.svg)](https://github.com/pitamar123/lumenfold/actions/workflows/ci.yml)

---

## Install on Android (APK)

Download the signed **`lumenfold-v1.0.0-arm64.apk`** (16.6 MB, recommended for modern Android phones) from [GitHub Releases](https://github.com/pitamar123/lumenfold/releases/tag/v1.0.0) or directly via [releases/lumenfold-v1.0.0-arm64.apk](https://github.com/pitamar123/lumenfold/raw/main/releases/lumenfold-v1.0.0-arm64.apk) — 100% offline, zero accounts, zero ads, zero `INTERNET` permission.

---

## Highlights

- **Exact 2D Analytical Optical Engine (Pure Dart):** Real-time raycasting across beveled silvered mirrors (`22.5°` detents), flint-glass dispersion prisms (splitting white light into Amber, Cyan, and Rose), dichroic beam splitters, chromatic filters, translucent quartz receptor crystals, and basalt occluders.
- **Additive Spectral Synthesis:** Converge primary beams directly on composite crystals to forge **Emerald** (Amber + Cyan), **Violet** (Cyan + Rose), and **Coral** (Amber + Rose).
- **24 Handcrafted Solver-Verified Levels (3 Chapters):** *I · First Light*, *II · Chromatic*, and *III · Confluence*, complete with Par mastery facets, Undo, Reset, and non-spoiling Optical Ghost Hints.
- **Offline Daily Refraction + Interactive 7-Day Archive:** Deterministic date-seeded daily puzzles with full 4-way chirality-preserving symmetry and DST-safe local streaks.
- **Light Loom Studio:** Freeform obsidian optical bench with 3 curated sculptures (*Cathedral*, *Starburst*, *Prism Weaver*), color cycling, Undo, Clean Canvas mode, and automatic offline persistence.
- **120Hz Split-Layer Renderer & Native Kotlin Audio/Haptics:**
  - Dual `RepaintBoundary` layers (static optical plate + dynamic batched-path spectral rays) with cached `TextPainter`s and zero-allocation inner loops.
  - Lock-free 16-voice stereo PCM16 **Kotlin `AudioTrack` crystalline synthesizer** (`OpticalSynthEngine.kt`) running at the device's native HAL sample rate (48kHz fast-track) with ping-pong shimmer delay and full `AudioFocus` lifecycle safety.
  - Android 11/12+ `VibrationEffect.Composition` hardware haptic primitives (`HapticEngine.kt`) with amplitude-aware fallback.
  - Colorblind-safe **Spectral Glyphs** mode, **Reduced Motion** support, live TalkBack `Semantics`, and WCAG AA+ contrast.

---

## Architecture

```text
android/app/src/main/kotlin/io/lumenfold/lumenfold/
  MainActivity.kt            # Edge-to-edge, lazy native services, lifecycle hooks
  OpticalSynthEngine.kt      # Lock-free 16-voice stereo PCM16 AudioTrack synth + AudioFocus
  HapticEngine.kt            # VibrationEffect.Composition primitives + amplitude-safe fallback
  StorageBridge.kt           # Single-threaded off-UI-thread atomic SharedPreferences

lib/
  app/                       # Theme tokens, WCAG contrast, root lifecycle app
  core/optics/               # Pure-Dart SpectralColor, RayTracer, 24 levels, DailyGenerator, Presets
  core/persistence/          # Versioned JSON AppRepository with corruption recovery
  core/platform/             # SoundEngine, HapticService, KeyValueStore abstractions + test fakes
  features/game/             # AppController, BenchController, 120Hz CustomPainters, Screens & Modals
```

---

## Development & Verification

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

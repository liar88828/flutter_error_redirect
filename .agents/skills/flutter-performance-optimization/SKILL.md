---
name: flutter-performance-optimization
description: >-
  Flutter UI and runtime performance optimization checklist. Use when writing,
  reviewing, or refactoring Flutter widgets, lists, async computations, or
  image assets to avoid jank, unnecessary rebuilds, and memory bloat.
---

# Flutter Performance Optimization

Apply these rules when building or refactoring Flutter UI, state, and assets.

## 1. Avoid Methods That Return Widgets

- **Do not** extract UI into helper methods like `Widget _buildCard()` inside a `State` or `StatelessWidget`.
- **Instead**, extract a dedicated `StatelessWidget` (or `StatefulWidget`) class with a `const` constructor whenever possible.
- **Why**:
  - Widget classes have their own `Element` and `BuildContext`, scoping rebuilds to only the subtree that changed.
  - `const` widget instances are skipped during parent rebuilds.
  - Helper methods force the entire parent `build()` to re-execute their subtree and can hide `BuildContext` bugs (e.g. stale `Theme.of(context)` / `ScaffoldMessenger`).

## 2. Prefer `ListView.builder()` Over Passing a List of Widgets

- **Do not** pass `children: items.map((e) => ItemTile(e)).toList()` to `ListView(...)` or `Column(...)` for long or dynamic lists.
- **Instead**, use `ListView.builder` (or `ListView.separated` / `SliverList.builder`) with `itemCount` and `itemBuilder`.
- **Why**: `ListView.builder` lazily builds and recycles only the children visible in the viewport (plus cache extent), avoiding upfront layout/memory cost for off-screen items.

## 3. Avoid Heavy Logic and Repeated Calculations Inside `build()`

- Keep `build()` pure, fast, and focused on widget tree composition.
- **Do not** sort/filter large collections, parse JSON, compile `RegExp`, or run expensive loops inside `build()`.
- **Instead**:
  - Precompute or memoize derived state in `initState()`, `didUpdateWidget()`, state notifiers, or repository/service layers.
  - Move `RegExp` and constant lookup tables to `static final` / `const` fields.

## 4. Use Isolates for Heavy Computations

- **Do not** block the main UI isolate with CPU-bound work (large JSON decoding, image processing, encryption, bulk parsing/filtering).
- **Instead**, offload heavy work with `Isolate.run(() => ...)` (or `compute(...)`).
- **Why**: Keeps the UI thread free to hit 60/120 FPS without dropped frames or frozen animations.

## 5. Optimize Images for Performance

### Use Multiple Resolutions
- Provide resolution-aware asset variants (`1.0x` base, `2.0x/`, `3.0x/`) so Flutter picks the asset matching `MediaQuery.devicePixelRatio` instead of decoding oversized images on lower-DPI screens.

### Use the Right Image Format
- Use **WebP** (smaller file size than PNG/JPEG with transparency support) for raster photos and complex graphics.
- Use **SVG** (e.g. `flutter_svg`) or vector icon fonts for crisp, scalable icons and simple illustrations.
- Use **PNG** only when lossless alpha is required and WebP isn't suitable; **JPEG** for photos without transparency.

### Compress and Size Images Properly
- Resize and compress image assets to the maximum display dimensions needed before bundling.
- For network or large local raster images, pass `cacheWidth` / `cacheHeight` to `Image.asset` / `Image.network` (or `ResizeImage`) so the decoded bitmap in GPU/RAM matches the rendered size.

## 6. Reduce Rebuilds

- Use `const` constructors wherever possible.
- Keep `setState` scoped to small widgets, and split large `build()` methods into separate widget classes (not helper methods).
- Use granular state selectors (`context.select`, Riverpod `select`, `BlocSelector`) so widgets rebuild only on the data they use.
- Never do heavy work (sorting, parsing, filtering) inside `build()`.

## 7. Lists and Scrolling

- Use `ListView.builder` / `GridView.builder` / slivers, never `ListView(children: [...])` for long lists.
- Set `itemExtent` or `prototypeItem` when item heights are fixed.
- Avoid `shrinkWrap: true` on large lists.

## 8. Rendering

- Avoid `Opacity`, `ClipRRect`, and `saveLayer`-triggering widgets in hot paths. Use `AnimatedOpacity`, `FadeTransition`, or pre-colored assets instead.
- Wrap expensive, independently repainting subtrees in `RepaintBoundary`.
- Use `AnimatedBuilder` with its `child` parameter so static parts aren't rebuilt each frame.
- Impeller is the default renderer on iOS and Android, so shader-compilation jank is mostly gone. Don't bother with SkSL warmup anymore.

## 9. Images and Assets (Caching & Preloading)

- Set `cacheWidth` / `cacheHeight` on `Image.network` / `Image.asset` to decode at display size.
- Use `cached_network_image`, and serve WebP or properly sized images.
- Precache key images with `precacheImage`.

## 10. Heavy Computation

- Move JSON parsing and heavy processing off the UI thread with `compute()` or `Isolate.run()`.

## 11. Startup and Size

- Defer non-critical init until after `runApp`.
- Use deferred components or lazy-load routes and heavy packages.
- Release builds only: `flutter build apk --release --obfuscate --split-debug-info=build/symbols --split-per-abi`
- Remove unused packages and run `flutter build apk --analyze-size`.

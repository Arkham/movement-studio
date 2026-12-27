# Contributing

Start with the [setup instructions](README.md). For a visual bug, include the tab URL, selected part, browser, and a screenshot. For a mechanical correction, please include the part number, viewing side, and a reference or measurement. Link to source material rather than attaching someone else’s files.

## Where to make a change

- `src/Main.elm` connects `Studio.Shell` to `Session`, `Simulation` and `Presentation`. `src/Viewport.elm` handles the watch camera, crown and rotor. `src/References.elm` defines photo sources and poses.
- `src/Catalogue.elm` defines the original figures and manual markers. `src/Disassembly.elm` maps them to the shared removal plan. Keep scene layers independent of the CAD part count.
- `../../shared/elm/Cad/Solid.elm` defines the solid primitives. `src/Cad.elm` defines the assembly, interfaces and report. The subsystem modules specify the parts in millimetres. Change a part there rather than patching a rendered mesh.
- `src/CadDrive.elm` and `src/CadScene.elm` connect the movement to the CAD assembly. `src/stage.js` and `src/cad-meshes.js` render it.
- `../../shared/cad/kernel.mjs` builds and measures solids. `cad/kernel.mjs` verifies the Seiko assembly. The scripts in `cad/check-*.mjs` check interfaces, motion samples, and agreement between the views.

## Before opening a pull request

Run `npm ci` at the repository root, then run these from `movements/seiko-7009/`:

```sh
npm run format:check
npm test
npm run build
npm run check:cad-sync -- --dist
```

Use `elm-format` for Elm files. The Nix shell includes it. From the repository root, `nix flake check` runs the same checks against a clean build.

The checked-in `public/cad-nominal.json` and `public/cad-nominal.bin` let a fresh checkout start without a full CAD run. The JSON holds the verification report and mesh layout; the binary holds the deflated mesh data. The build validates their fingerprints and rebuilds them when needed. Do not edit them by hand. Include the regenerated file with geometry changes, and add a test that would catch the original problem.

A bake that rebuilds any part uses up to 10 workers, limited by CPU count and memory. Set `CAD_WORKERS=1` to run serially or `CAD_TRACE=1` to log timings. `npm run bake:cad` reuses unchanged part meshes and fit measurements from `elm-stuff/cad-cache/`. Normal builds skip baking when the bundle matches.

The root Nix build checks that the bundle matches the Elm geometry and CAD code, that its recorded verification passed, and that its meshes agree with the scene. For an independent re-run of every CAD check, run `npm run verify:cad`.

For a full verification report and STEP file, run `npm run export:step`. Both go into `dist/`.

## Comparing the model

Choose **Disassembly** (`?tab=disassembly`) to compare each figure with the parts still in place. The model uses a fixed display time. The slider counts 55 removals; the figure numbers skip 54. **Manual** opens the bundled Seiko 7009A technical guide. The footer browses pages independently. In Disassembly, selecting a part follows its figure, and diagram markers on pages 2–3 select parts. In **Overlay**, choose a view to compare the live CAD model with its reference photograph. The camera calibration in `src/photo-overlay.js` applies to the entire view, not individual parts.

The model mixes documented dimensions with estimates. Sampled clearance checks do not certify manufacturing tolerances, spring forces, or a fully contact-driven movement. In particular, the calendar uses prescribed motion to finish indexing. Please keep those distinctions explicit when changing the mechanics.

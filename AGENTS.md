# Movement Studio

- Work in this repository. Leave the original `seiko-7009` and `st-36` sibling repositories and published sites untouched. Use `arkham/` for new branches. Commit tested changes locally; don't push or deploy unless asked.
- **Share behavior, not assumptions.** Look in `shared/elm/Studio/`, `shared/elm/Watch/`, `shared/renderer/` and `shared/styles/` before writing UI, interaction or simulation code. Fix common behavior once. Don't copy an existing watch's `Main.elm` or renderer, or branch on movement IDs in shared code.
- Keep geometry, mechanical constraints, drive logic, verification, calibration and evidence in `movements/<slug>/`. Keep presentation out of CAD fingerprints. A private change must not rebake another movement.
- Scaffold with `npm run new -- <slug>`. Match folder, workspace and URL (`st-36`, not `st36`). Start with `Studio.Viewer`; compose `Studio.Shell` and shared studies for a working watch. See `README.md` for extension points and Nix lockfile steps.
- Check the exact calibre and part code against manuals, photos and teardown footage. Label estimates; cite sources in the movement's `CREDITS.md`. Keep downloaded research in ignored `elm-stuff/reference/`. Don't redistribute unlicensed material.
- Preserve service numbering and grouped removals. CAD solids, components and removal steps are not interchangeable. Check internal fits and moving clearances across the full travel, not just the resting pose. Don't hide interference by relaxing tolerances.

## Verification

Run from the repository root after `npm ci`. Use the project's Elm cache (`export ELM_HOME="$PWD/elm-stuff"`) and `elm-format`.

- Private changes: `npm test -w <slug>` and `npm run build -w <slug>`. For geometry, follow that movement's `CONTRIBUTING.md`; regenerate and commit affected `public/cad-nominal.*` files together. Never edit generated bundles by hand.
- Shared changes: `npm test` and `npm run format:check`. Validate Elm with `elm-format --validate shared/elm movements/*/{src,tests} templates/movement/{src,tests}`.
- UI: `npm run test:browser` (both watches and the starter). Check desktop and mobile. For generator or cache changes run `npm run test:starter`. After a Seiko build, `npm run check:cad-sync -w seiko-7009 -- --dist` checks the shipped meshes.
- Add a regression test for fixes. Report what actually ran, including failures or skipped checks.

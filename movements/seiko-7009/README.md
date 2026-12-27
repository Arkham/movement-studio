# A working Seiko 7009 mechanical watch in Elm and CAD

Since I read https://ciechanow.ski/mechanical-watch I've always dreamt to build a working mechanical movement from scratch. And since the advent of smart language models, I've tried every six months or so to build one. And so far, I've always horribly failed. But this time I made a lot of good progress by instructing the agent to use https://replicad.xyz as a way to verify the design so that it's physically plausible.

Here's how it works:

- Elm defines the parts and their motion.
- Open CASCADE, via Replicad’s WebAssembly bindings, checks how the parts fit together.
- Three.js renders the movement, and Vite serves the app.

Collection path: `/seiko-7009/` · Guided view: `/seiko-7009/?tab=disassembly`

## Run locally

From the [Movement Studio root](../../README.md) with Node.js 22.13 or newer:

```sh
npm ci
npm run dev -- seiko-7009
```

With Nix, run `nix develop` first.

Open Vite’s URL in a WebGL 2 browser. In **Exploded**, use **Complete stack**, **Numbered tray** or **Disassembly**. Hover or focus a tray item for its name and available Seiko part number. Select it to compare the part with its position, then open **Manual** to follow the corresponding Seiko figures or browse the six pages independently. Use the arrow keys or the slider to change steps. After editing Elm, run `npm run elm -w seiko-7009` to recompile. CAD changes can take several minutes to verify.

## Other stuff

[Contributing](CONTRIBUTING.md) · [Credits](CREDITS.md) · [MIT License](LICENSE)

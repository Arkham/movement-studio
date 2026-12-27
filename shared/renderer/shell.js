import "@fontsource-variable/jost";
import "../styles/studio.css";
import "@fontsource-variable/noto-sans-display";
import "@fontsource/ibm-plex-mono/400.css";
import {
  CalendarDays,
  Clock3,
  BookOpen,
  Upload,
  Download,
  createElement,
  ArrowLeft,
  ArrowRight,
  Blend,
  Boxes,
  Orbit,
  Disc3,
  Cog,
  GitFork,
  Aperture,
  Layers,
  SlidersHorizontal,
  EyeOff,
  Eye,
  RotateCcw,
  X,
  Scan,
  Info,
  Pause,
  Play,
  StepForward,
  Menu,
  Box,
  Plus,
  Minus,
  FlipVertical2,
  Minimize,
  Maximize,
  Move3d,
  Mouse,
  Volume2,
  VolumeX,
  Watch,
  CircleDot,
} from "lucide";
const icons = {
  ArrowLeft,
  ArrowRight,
  CalendarDays,
  Clock3,
  BookOpen,
  Upload,
  Download,
  Blend,
  Boxes,
  CircleDot,
  Orbit,
  Disc3,
  Cog,
  GitFork,
  Aperture,
  Layers,
  SlidersHorizontal,
  EyeOff,
  Eye,
  RotateCcw,
  X,
  Scan,
  Info,
  Pause,
  Play,
  StepForward,
  Menu,
  Box,
  Plus,
  Minus,
  FlipVertical2,
  Minimize,
  Maximize,
  Move3d,
  Mouse,
  Volume2,
  VolumeX,
  Watch,
  // Two wheels in mesh, drawn on Lucide's 24-unit grid.
  GearPair: [
    ["circle", { cx: 8.5, cy: 12, r: 6.5 }],
    ["circle", { cx: 18.5, cy: 12, r: 3.5 }],
  ],
};
customElements.define(
  "ui-icon",
  class extends HTMLElement {
    static observedAttributes = ["name"];
    attributeChangedCallback(_, old, n) {
      this.replaceChildren(createElement(icons[n]));
    }
  },
);

export function mount(data) {
  const tab = currentTab();
  const app = window.Elm.Main.init({
    node: document.getElementById("app"),
    flags: data ? { ...data, tab } : tab,
  });
  connectHistory(app);
  return app;
}

function currentTab() {
  return new URL(location.href).searchParams.get("tab") ?? "dial";
}

function connectHistory(app) {
  const update = (method) => (tab) => {
    const url = new URL(location.href);
    url.searchParams.set("tab", tab);
    history[method](null, "", url);
  };
  app.ports.pushTab.subscribe(update("pushState"));
  app.ports.replaceTab?.subscribe(update("replaceState"));
  window.addEventListener("popstate", () =>
    app.ports.popTab.send(currentTab()),
  );
}

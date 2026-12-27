import { mount } from "../../../shared/renderer/shell.js";
import "./style.css";
import "./photo-overlay";
import { installAudio, tickSample } from "../../../shared/renderer/audio.js";
import { Stage } from "./stage";
import { PdfPage } from "./pdf";
import { CadStage } from "./cad-stage";

const voice = { pitch: 1, decay: 1 };
installAudio(voice, (rate) => [tickSample(rate, 0, 1, voice)]);
customElements.define("watch-stage", Stage);
customElements.define("pdf-page", PdfPage);
customElements.define("cad-stage", CadStage);

Promise.allSettled([
  document.fonts.load('500 87px "Jost Variable"'),
  document.fonts.load('640 92px "Noto Sans Display Variable"'),
]).then(() => {
  mount();
});

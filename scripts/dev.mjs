import { createServer } from "vite";
import { movements } from "./movements.mjs";

const apps = movements();
const slug = process.argv[2];
if (slug && !apps.some((app) => app.slug === slug))
  throw Error("Choose a movement: " + apps.map((app) => app.slug).join(", "));

const server = await createServer();
await server.listen();
server.printUrls();
for (const app of apps) {
  if (!slug || slug === app.slug)
    console.log(new URL(app.slug + "/", server.resolvedUrls.local[0]).href);
}
server.bindCLIShortcuts();

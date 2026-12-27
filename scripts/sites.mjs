import { readFile } from "node:fs/promises";
import { join } from "node:path";

// Starting the gallery must not start any movement's optimizer or watcher.
export function lazySites(apps, prepare, open) {
  const bySlug = new Map(apps.map((app) => [app.slug, app]));
  const sites = new Map();
  let closing = false;
  async function start(app) {
    await prepare(app.slug);
    if (closing) throw Error("Server is closing");
    return open(app, "/" + app.slug + "/");
  }

  async function handle(req, res, next) {
    const [path] = req.url.split("?");
    const [, slug] = path.split("/");
    const app = bySlug.get(slug);
    if (!app || !path.startsWith("/" + slug + "/") || closing) return next();
    try {
      if (path === "/" + slug + "/cover.webp") {
        if (!app.cover) {
          res.writeHead(404);
          res.end();
          return;
        }
        const bytes = await readFile(join(app.dir, "public/cover.webp"));
        res.writeHead(200, {
          "Content-Type": "image/webp",
          "Content-Length": bytes.length,
          "Cache-Control": "no-cache",
        });
        res.end(req.method === "HEAD" ? undefined : bytes);
        return;
      }
      if (!sites.has(slug)) {
        const opening = start(app).catch((error) => {
          sites.delete(slug);
          throw error;
        });
        sites.set(slug, opening);
      }
      const site = await sites.get(slug);
      if (!closing) site.middlewares(req, res, next);
    } catch (error) {
      next(error);
    }
  }
  async function close() {
    closing = true;
    const pending = [...sites.values()];
    sites.clear();
    await Promise.all(
      pending.map((site) =>
        site.then(
          (s) => s.close(),
          () => {},
        ),
      ),
    );
  }
  return { handle, close };
}

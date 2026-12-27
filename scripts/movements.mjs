import { existsSync, readFileSync, readdirSync } from "node:fs";
import { resolve } from "node:path";

export const root = resolve(import.meta.dirname, "..");

export function validSlug(slug) {
  return (
    typeof slug === "string" &&
    !["all", "assets", "default", "starter"].includes(slug) &&
    /^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(slug)
  );
}

export function movements() {
  return readdirSync(resolve(root, "movements"), { withFileTypes: true })
    .filter((entry) => entry.isDirectory() && !entry.name.startsWith("."))
    .map(({ name: slug }) => {
      const dir = resolve(root, "movements", slug);
      const pkg = JSON.parse(
        readFileSync(resolve(dir, "package.json"), "utf8"),
      );
      if (!validSlug(slug) || pkg.name !== slug)
        throw Error(
          "Movement folder and workspace must share a lowercase slug: " + slug,
        );
      const { title, summary } = pkg.studio;
      const cover = existsSync(resolve(dir, "public/cover.webp"));
      return { slug, dir, title, summary, cover };
    })
    .sort((a, b) => a.slug.localeCompare(b.slug));
}

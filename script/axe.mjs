// axe accessibility check (#47): serves the built _site, opens each page in
// light and dark, and fails on any serious or critical WCAG 2.2 AA violation.
//   npm ci && npx playwright install chromium   (once)
//   bundle exec jekyll build && npm run axe
import { createServer } from "node:http";
import { readFile, stat } from "node:fs/promises";
import { extname, join, normalize } from "node:path";
import { chromium } from "playwright";
import { AxeBuilder } from "@axe-core/playwright";

const SITE = "_site";
const PAGES = ["/", "/notes", "/note/Rolodex", "/note/Concept-Vue-3-Composables"];
const THEMES = ["light", "dark"];
const TAGS = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];
const BLOCKING = new Set(["serious", "critical"]);
const TYPES = {
  ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript",
  ".svg": "image/svg+xml", ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg",
  ".webp": "image/webp", ".ico": "image/x-icon", ".json": "application/json",
  ".xml": "application/xml", ".woff2": "font/woff2",
};

const isFile = async (p) => (await stat(p).catch(() => null))?.isFile() ?? false;

// Resolve /note/Rolodex to note/Rolodex.html the way Netlify serves the site.
async function resolve(urlPath) {
  const base = join(SITE, normalize(decodeURIComponent(urlPath)).replace(/^(\.\.[/\\])+/, ""));
  for (const p of [base, `${base}.html`, join(base, "index.html")]) if (await isFile(p)) return p;
  return null;
}

const server = createServer(async (req, res) => {
  const file = await resolve(new URL(req.url, "http://localhost").pathname);
  if (!file) return res.writeHead(404).end("not found");
  res.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream" });
  res.end(await readFile(file));
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const origin = `http://127.0.0.1:${server.address().port}`;

const browser = await chromium.launch();
let failures = 0;
try {
  for (const theme of THEMES) {
    const context = await browser.newContext({ colorScheme: theme });
    for (const path of PAGES) {
      const page = await context.newPage();
      const response = await page.goto(origin + path, { waitUntil: "load" });
      if (!response?.ok()) {
        console.log(`axe: ${path} [${theme}] returned ${response?.status()}`);
        failures++;
        continue;
      }
      // Let entrance animations (e.g. the Rolodex's spindle-deal fade) finish,
      // or color-contrast measures a half-faded card and fails at random.
      await page.evaluate(() => Promise.all(document.getAnimations().map((a) => a.finished.catch(() => {}))));
      const { violations } = await new AxeBuilder({ page }).withTags(TAGS).analyze();
      for (const v of violations.filter((v) => BLOCKING.has(v.impact))) {
        failures++;
        console.log(`axe: ${path} [${theme}] ${v.impact} ${v.id}: ${v.help} (${v.helpUrl})`);
        for (const node of v.nodes.slice(0, 5)) console.log(`    ${node.target.join(" ")}`);
        if (v.nodes.length > 5) console.log(`    …and ${v.nodes.length - 5} more`);
      }
      await page.close();
    }
    await context.close();
  }
} finally {
  await browser.close();
  server.close();
}

console.log(failures ? `axe: ${failures} blocking issue(s)` : `axe: clean (${PAGES.length} pages x ${THEMES.length} themes)`);
process.exit(failures ? 1 : 0);

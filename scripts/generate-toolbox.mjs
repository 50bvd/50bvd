#!/usr/bin/env node
// Generates the README header (header.svg) and the "Toolbox" icon rows
// (toolbox-systems.svg, toolbox-languages.svg).
//
// Icons are embedded directly in the SVGs so the README does not depend on
// a third-party icon service. Sources: Devicon (MIT) and Simple Icons (CC0).
//
// Usage:
//   npm i --no-save devicon simple-icons
//   node scripts/generate-toolbox.mjs

import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const simpleIcons = require("simple-icons");
const deviconDir = require.resolve("devicon/package.json").replace(/package\.json$/, "icons");

const FONT = "-apple-system,BlinkMacSystemFont,'Segoe UI','Noto Sans',Helvetica,Arial,sans-serif";
const MONO = "ui-monospace,SFMono-Regular,'SF Mono',Menlo,Consolas,'Liberation Mono',monospace";

const HEADER_TITLE = "50bvd";
const HEADER_SUBTITLE = "System Administrator · Linux · Windows Server · VMware · Docker";

// Each icon: { name, devicon } | { name, simple } | { name, text, color } |
// { name, svg } (inline markup drawn on a 24x24 grid).
// `fill` recolors monochrome logos that would be invisible on a dark tile;
// `wide` enlarges wordmark logos.
const ROWS = {
  systems: [
    { name: "Linux", simple: "siLinux", fill: "#ffffff" },
    { name: "Windows", devicon: "windows11/windows11-original" },
    { name: "VMware", simple: "siVmware", fill: "#ffffff", wide: true },
    { name: "Docker", devicon: "docker/docker-original" },
    // Oracle's capsule symbol; Devicon only ships a heavy wordmark.
    { name: "Oracle", svg: '<rect x="1.5" y="6" width="21" height="12" rx="6" fill="none" stroke="#c74634" stroke-width="3"/>' },
  ],
  languages: [
    { name: "Rust", devicon: "rust/rust-original", fill: "#ffffff" },
    { name: "C#", devicon: "csharp/csharp-original" },
    { name: "JavaScript", devicon: "javascript/javascript-original" },
    { name: "C", devicon: "c/c-original" },
    { name: "Bash", devicon: "bash/bash-plain", fill: "#ffffff" },
    { name: "Ruby", devicon: "ruby/ruby-original" },
    { name: "Perl", simple: "siPerl", fill: "#39a0d6" },
    { name: "Assembly", text: "ASM", color: "#6e9eff" },
  ],
};

const TILE = 52;
const ICON = 30;
const GAP = 12;
const LABEL_H = 22;
const TILE_BG = "#161b22";
const TILE_BORDER = "#30363d";
const LABEL_COLOR = "#8b949e";

function escapeXML(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// Returns { viewBox, body } for an icon, with ids prefixed to avoid clashes
// between icons that share gradient ids.
function loadIcon(icon, prefix) {
  if (icon.svg) return { viewBox: "0 0 24 24", body: icon.svg };
  if (icon.simple) {
    const si = simpleIcons[icon.simple];
    const fill = icon.fill || `#${si.hex}`;
    return { viewBox: "0 0 24 24", body: `<path fill="${fill}" d="${si.path}"/>` };
  }
  const raw = readFileSync(`${deviconDir}/${icon.devicon}.svg`, "utf8");
  const viewBox = raw.match(/viewBox="([^"]+)"/)[1];
  let body = raw.replace(/^[\s\S]*?<svg[^>]*>/, "").replace(/<\/svg>\s*$/, "");
  body = body
    .replace(/id="([^"]+)"/g, `id="${prefix}-$1"`)
    .replace(/url\(#([^)]+)\)/g, `url(#${prefix}-$1)`)
    .replace(/(xlink:)?href="#([^"]+)"/g, `$1href="#${prefix}-$2"`);
  if (icon.fill) {
    body = body.replace(/fill="[^"]*"/g, `fill="${icon.fill}"`);
    body = `<g fill="${icon.fill}">${body}</g>`;
  }
  return { viewBox, body };
}

function renderRow(key, icons) {
  const width = icons.length * TILE + (icons.length - 1) * GAP + 2;
  const height = TILE + LABEL_H + 2;
  let tiles = "";
  icons.forEach((icon, i) => {
    const x = 1 + i * (TILE + GAP);
    const cx = x + TILE / 2;
    const size = icon.wide ? Math.round(TILE * 0.78) : ICON;
    const off = (TILE - size) / 2;
    let inner;
    if (icon.text) {
      inner = `<text x="${cx}" y="${1 + TILE / 2 + 5}" font-size="15" font-weight="700" fill="${icon.color}" text-anchor="middle" font-family="${MONO}">${escapeXML(icon.text)}</text>`;
    } else {
      const { viewBox, body } = loadIcon(icon, `${key}${i}`);
      inner = `<svg x="${x + off}" y="${1 + off}" width="${size}" height="${size}" viewBox="${viewBox}">${body}</svg>`;
    }
    tiles += `
  <g>
    <title>${escapeXML(icon.name)}</title>
    <rect x="${x}" y="1" width="${TILE}" height="${TILE}" rx="12" fill="${TILE_BG}" stroke="${TILE_BORDER}" />
    ${inner}
    <text x="${cx}" y="${TILE + LABEL_H - 4}" font-size="11" fill="${LABEL_COLOR}" text-anchor="middle" font-family="${FONT}">${escapeXML(icon.name)}</text>
  </g>`;
  });
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${tiles}
</svg>
`;
}

// Wave banner: dark-to-blue gradient with a soft wave along the bottom edge.
function renderHeader() {
  const w = 1200;
  const h = 260;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" font-family="${FONT}">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#0d1117" /><stop offset=".55" stop-color="#0f2a5c" /><stop offset="1" stop-color="#1f6feb" />
    </linearGradient>
  </defs>
  <path fill="url(#bg)" d="M0 0H${w}V200C1050 250 900 170 720 200S380 255 200 215 40 190 0 205Z" />
  <path fill="#1f6feb" opacity=".25" d="M0 225C160 195 330 250 540 222S900 185 1040 222 1170 240 1200 232V250C1100 262 950 228 760 246S360 262 180 240 30 232 0 240Z" />
  <text x="${w / 2}" y="112" font-size="76" font-weight="700" fill="#ffffff" text-anchor="middle" letter-spacing="2">${escapeXML(HEADER_TITLE)}</text>
  <text x="${w / 2}" y="160" font-size="24" fill="#c9d1d9" text-anchor="middle" letter-spacing=".5">${escapeXML(HEADER_SUBTITLE)}</text>
</svg>
`;
}

writeFileSync("header.svg", renderHeader());
console.error("Wrote header.svg");
for (const [key, icons] of Object.entries(ROWS)) {
  const file = `toolbox-${key}.svg`;
  writeFileSync(file, renderRow(key, icons));
  console.error(`Wrote ${file} (${icons.length} icons)`);
}

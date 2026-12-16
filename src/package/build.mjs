// SPDX-License-Identifier: MIT
// Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
//
// build.mjs - Build the site into site/.
//
//   site/index.html        the one page, naming the files below
//   site/assets/           the script, the stylesheet and the fonts, each
//                          named for its contents
//   site/<the rest>        everything in public/, as it is
//
// A file named for its contents never changes under its name, so a browser
// can keep it for good. The page itself is the only thing that has to be
// asked for again.
//
// The page, the script and the stylesheet are also written compressed,
// beside the originals, for the server to hand out as they are.

import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { brotliCompressSync, constants, gzipSync } from 'node:zlib';
import { build } from 'esbuild';

const OUT = 'site';

const result = await build({
  entryPoints: [
    { in: 'src/main.tsx', out: 'site' },
    { in: 'src/site.css', out: 'site' },
  ],
  outdir: OUT + '/assets',
  entryNames: '[name]-[hash]',
  assetNames: '[name]-[hash]',
  bundle: true,
  format: 'esm',
  platform: 'browser',
  target: ['chrome111', 'firefox115', 'safari16.2'],
  jsx: 'automatic',
  minify: true,
  sourcemap: false,
  define: { 'process.env.NODE_ENV': '"production"' },
  loader: { '.woff2': 'file', '.woff': 'file', '.png': 'dataurl' },
  metafile: true,
  logLevel: 'info',
});

const written = Object.keys(result.metafile.outputs);
const script = written.filter((name) => /\/site-[^/]+\.js$/.test(name))[0];
const styles = written.filter((name) => /\/site-[^/]+\.css$/.test(name))[0];
if (!script || !styles) {
  throw new Error('The build wrote no script or no stylesheet: ' + written.join(', '));
}

// Read and written, not copied in place by the system: on a folder shared
// into a container that has been seen to leave files empty and unreadable.
function copyFolder(from, to) {
  mkdirSync(to, { recursive: true });
  for (const entry of readdirSync(from, { withFileTypes: true })) {
    if (entry.isDirectory()) copyFolder(join(from, entry.name), join(to, entry.name));
    else writeFileSync(join(to, entry.name), readFileSync(join(from, entry.name)));
  }
}

copyFolder('public', OUT);

const page = readFileSync('src/index.html', 'utf8')
  .replace('SITE_JS', basename(script))
  .replace('SITE_CSS', basename(styles));
writeFileSync(OUT + '/index.html', page);

for (const name of [OUT + '/index.html', script, styles]) {
  const content = readFileSync(name);
  writeFileSync(name + '.gz', gzipSync(content, { level: 9 }));
  writeFileSync(
    name + '.br',
    brotliCompressSync(content, { params: { [constants.BROTLI_PARAM_QUALITY]: constants.BROTLI_MAX_QUALITY } }),
  );
}

console.log('Site written to ' + OUT + '/: ' + basename(script) + ', ' + basename(styles));

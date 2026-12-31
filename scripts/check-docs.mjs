#!/usr/bin/env node
// docs:check - verify internal documentation links, site pages and the /docs/ base.
// Usage: npm run docs:build && npm run docs:check
import { readdir, readFile, stat } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { dirname, extname, join, relative, resolve, sep } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const docsDir = join(root, 'docs')
const distDir = join(docsDir, '.vitepress', 'dist')
const base = '/docs/'
const failures = []
let markdownCount = 0
let linkCount = 0

async function walk(dir, filter) {
  const out = []
  let entries
  try {
    entries = await readdir(dir, { withFileTypes: true })
  } catch {
    return out
  }
  for (const entry of entries) {
    if (entry.name === 'node_modules' || entry.name === '.vitepress' || entry.name === 'public' || entry.name === 'dist') continue
    const full = join(dir, entry.name)
    if (entry.isDirectory()) out.push(...await walk(full, filter))
    else if (filter(full)) out.push(full)
  }
  return out
}

function isInside(parent, child) {
  const rel = relative(parent, child)
  return rel === '' || (!rel.startsWith('..') && !rel.startsWith(sep) && rel !== '..')
}

function cleanTarget(raw) {
  let t = raw.trim()
  if (t.startsWith('<') && t.endsWith('>')) t = t.slice(1, -1)
  return t
}

// Drop fenced code blocks, then inline code spans, so code examples such as
// \`[function_name]([parameter_list])\` never look like markdown links.
function stripCode(text) {
  const lines = text.split(/\r?\n/)
  const kept = []
  let fence = null
  for (const line of lines) {
    const m = line.match(/^\s*(\x60{3,}|~{3,})/)
    if (fence) {
      if (m && m[1][0] === fence[0] && m[1].length >= fence.length) fence = null
      continue
    }
    if (m) {
      fence = m[1]
      continue
    }
    kept.push(line)
  }
  return kept.join('\n').replace(/\x60[^\x60\n]*\x60/g, '')
}

// 1. Markdown: internal links stay inside docs/ and point at existing files;
//    known drift strings from before V1 must be gone.
const mdFiles = (await walk(docsDir, (f) => extname(f).toLowerCase() === '.md')).sort()
for (const file of mdFiles) {
  markdownCount += 1
  const text = await readFile(file, 'utf8')
  const relFile = relative(root, file).split(sep).join('/')
  for (const forbidden of ['file:///', 'Languag_ Fundamentals', '0.7.5 in progress', 'not bumped yet']) {
    if (text.includes(forbidden)) failures.push(`${relFile}: contains stale text "${forbidden}"`)
  }
  const targets = []
  const scanText = stripCode(text)
  // Markdown inline links and images: [text](target) / ![alt](target)
  for (const m of scanText.matchAll(/\]\(([^)\s]+)(?:\s+["'][^"']*["'])?\)/g)) targets.push(m[1])
  // Reference-style definitions: [id]: target
  for (const m of scanText.matchAll(/^\s*\[[^\]]+\]:\s*(\S+)/gm)) targets.push(m[1])

  for (const rawTarget of targets) {
    if (!rawTarget) continue
    const target = cleanTarget(rawTarget)
    if (/^(https?:|mailto:|tel:)/i.test(target) || target.startsWith('//') || target.startsWith('#')) continue
    linkCount += 1
    const [pathPart, anchor] = target.split('#')
    if (!pathPart) continue
    if (/^[a-z][a-z0-9+.-]*:/i.test(pathPart)) {
      failures.push(`${relFile}: non-relative link "${target}"`)
      continue
    }
    let decoded
    try { decoded = decodeURIComponent(pathPart) } catch { decoded = pathPart }
    const resolved = resolve(dirname(file), decoded)
    if (!isInside(docsDir, resolved)) {
      failures.push(`${relFile}: link leaves docs/ ("${target}"); use a GitHub URL or keep the target inside docs/`)
      continue
    }
    if (!existsSync(resolved)) {
      failures.push(`${relFile}: broken link "${target}" (missing ${relative(root, resolved).split(sep).join('/')})`)
      continue
    }
    try {
      const st = await stat(resolved)
      if (st.isDirectory() && !existsSync(join(resolved, 'index.md')) && !existsSync(join(resolved, 'index.html'))) {
        failures.push(`${relFile}: link "${target}" points at a directory without index`)
      }
    } catch {
      failures.push(`${relFile}: cannot stat "${target}"`)
    }
  }
}

// 2. Generated site: build must exist, every markdown page must have HTML,
//    every root-absolute URL must use the /docs/ base, and the icon must exist.
if (!existsSync(distDir)) {
  failures.push('docs/.vitepress/dist is missing; run "npm run docs:build" before "npm run docs:check"')
} else {
  const htmlFiles = (await walkDist(distDir)).sort()
  const htmlSet = new Set(htmlFiles.map((f) => relative(distDir, f).split(sep).join('/')))
  for (const md of mdFiles) {
    const rel = relative(docsDir, md).split(sep).join('/')
    const expected = rel === 'index.md' ? 'index.html' : rel.replace(/\.md$/i, '.html')
    if (!htmlSet.has(expected)) failures.push(`site: missing generated page ${expected} (from docs/${rel})`)
  }
  if (!htmlSet.has('index.html')) failures.push('site: missing index.html')
  if (!existsSync(join(docsDir, 'public', 'icon.svg'))) failures.push('source: missing docs/public/icon.svg')
  if (!existsSync(join(distDir, 'icon.svg'))) failures.push('site: missing icon.svg in dist (docs/public/icon.svg)')
  let htmlCount = 0
  let assetRefs = 0
  for (const file of htmlFiles) {
    htmlCount += 1
    const relHtml = relative(distDir, file).split(sep).join('/')
    const html = await readFile(file, 'utf8')
    for (const m of html.matchAll(/(?:href|src)="([^"]+)"/g)) {
      const url = m[1]
      if (!url || url.startsWith('#') || url.startsWith('//') || /^(https?:|mailto:|data:|javascript:)/i.test(url)) continue
      if (url.startsWith('/')) {
        assetRefs += 1
        if (!url.startsWith(base)) {
          failures.push(`site/${relHtml}: root URL "${url}" does not use the ${base} base`)
        }
        if (url.startsWith(base + base)) {
          failures.push(`site/${relHtml}: doubled base in "${url}"`)
        }
      }
    }
  }
  const indexHtml = await readFile(join(distDir, 'index.html'), 'utf8')
  if (!indexHtml.includes(base + 'assets/')) failures.push('site: index.html does not load assets under /docs/assets/')
  if (!indexHtml.includes('OOP_Safety')) failures.push('site: index.html does not link OOP Safety')
  const oop = join(distDir, 'Ownership', 'OOP_Safety.html')
  if (!existsSync(oop)) failures.push('site: Ownership/OOP_Safety.html was not generated')
  else if (!(await readFile(oop, 'utf8')).includes('OOP Safety')) failures.push('site: OOP_Safety.html has no rendered content')
  console.log(`docs-check: ${markdownCount} markdown files, ${linkCount} internal links, ${htmlCount} HTML pages, ${assetRefs} root asset/page references`)
}

if (failures.length) {
  console.error(`docs-check: FAILED (${failures.length})`)
  for (const f of failures) console.error('  - ' + f)
  process.exit(1)
}
console.log(`docs-check: PASS (base ${base}, no broken internal links or stale drift text)`)

async function walkDist(dir) {
  const out = []
  async function rec(d) {
    for (const entry of await readdir(d, { withFileTypes: true })) {
      const full = join(d, entry.name)
      if (entry.isDirectory()) await rec(full)
      else if (extname(full).toLowerCase() === '.html') out.push(full)
    }
  }
  await rec(dir)
  return out
}

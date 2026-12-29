// Keep npm's bundled dependency graph. Only replace reviewed packages whose
// compatible fixes have not yet shipped in the npm distribution.
const fs = require('node:fs')
const path = require('node:path')
const { createRequire } = require('node:module')
const npmRoot = '/usr/local/lib/node_modules/npm'
const semver = createRequire(path.join(npmRoot, 'package.json'))('semver')

for (const [name, target] of Object.entries(require('./package.json').dependencies)) {
  if (!/^[a-z0-9-]+$/.test(name)) throw new Error(`Invalid package name: ${name}`)
  const bundled = path.join(npmRoot, 'node_modules', name)
  const patch = path.join(__dirname, 'node_modules', name)
  const current = require(path.join(bundled, 'package.json'))
  const replacement = require(path.join(patch, 'package.json'))
  if (current.name !== name || replacement.name !== name || replacement.version !== target) {
    throw new Error(`Unexpected package metadata for ${name}`)
  }
  if (semver.gte(current.version, target)) continue
  if (!semver.satisfies(target, '^' + current.version) ||
      fs.existsSync(path.join(bundled, 'node_modules')) ||
      fs.existsSync(path.join(patch, 'node_modules'))) {
    throw new Error(`Review npm's dependency tree before updating ${name}`)
  }
  console.log(`npm: ${name} ${current.version} -> ${target}`)
  fs.rmSync(bundled, { recursive: true })
  fs.cpSync(patch, bundled, { recursive: true })
}

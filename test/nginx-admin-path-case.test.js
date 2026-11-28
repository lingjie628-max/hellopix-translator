'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')

const root = path.join(__dirname, '..')

for (const relative of ['deploy/nginx/setup-domains.sh', 'deploy/nginx/hello-pix.conf']) {
  test(relative + ' 对 /apis/admin 的封锁必须大小写不敏感', () => {
    const source = fs.readFileSync(path.join(root, relative), 'utf8')
    assert.match(source, /location\s+~\*\s+\^\/apis\/admin\(\/\|\$\)\s*\{/)
    assert.doesNotMatch(source, /location\s+\^\~\s+\/apis\/admin\/\s*\{/)
  })
}

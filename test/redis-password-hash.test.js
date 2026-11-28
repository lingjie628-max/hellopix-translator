'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { createRedisSecurity } = require('../server/redis-security')

test('production security verifies passwords asynchronously', async () => {
  const sessionStore = {
    async set (_token, value) { return value },
    async get () { return null },
    async delete () {},
    async revokeSubject () { return 0 }
  }
  const security = createRedisSecurity({ redis: {}, sessionStore })
  const pending = security.hashPassword('AsyncPass123')
  assert.equal(typeof pending.then, 'function', '生产密码哈希必须返回 Promise，不能阻塞事件循环')
  const hash = await pending
  assert.equal(await security.verifyPassword({ password: hash }, 'AsyncPass123'), true)
  assert.equal(await security.verifyPassword({ password: hash }, 'WrongPass123'), false)
  assert.equal(
    await security.verifyPassword({ password: 'LegacyPass123' }, 'LegacyPass123'),
    true,
    '切换为异步 scrypt 不能锁死历史明文哈希账号'
  )
})

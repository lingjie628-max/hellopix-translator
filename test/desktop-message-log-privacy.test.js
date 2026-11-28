'use strict'

/**
 * 客户端日志只允许记录诊断元数据。
 *
 * 多开翻译软件的日志会被用户主动发来做排障，正文一旦落盘就是合同、报价、
 * 电话和地址的明文副本。事件名仍保留，正文只留长度或不可逆指纹。
 */

const test = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')

const root = path.join(__dirname, '..')
const translateIpc = fs.readFileSync(path.join(root, 'desktop/src/ipc/translate.js'), 'utf8')
const guest = fs.readFileSync(path.join(root, 'desktop/guest-inject.js'), 'utf8')

test('主进程翻译日志不记录 source_text 正文', () => {
  assert.doesNotMatch(translateIpc, /source_text=\s*['"]?\s*\+\s*JSON\.stringify/)
  assert.match(translateIpc, /source_len=/)
})

test('客页发送日志不记录最终正文', () => {
  assert.doesNotMatch(guest, /最终正文=\s*['"]?\s*\+\s*JSON\.stringify/)
  assert.doesNotMatch(guest, /正文=\s*['"]?\s*\+\s*JSON\.stringify/)
  assert.match(guest, /最终正文长度=/)
})

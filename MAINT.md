# MAINT — Hello Pix / 皮克斯多开翻译软件

- 启动：
  - Web/API 开发：`npm start`
  - 本地 Mock 冒烟：`NODE_ENV=development PORT=3100 PIX_ENABLE_DEMO_DATA=1 node server/index.js`
  - Desktop：`cd desktop && npm start`
- 入口：
  - API：`server/index.js`
  - 路由：`server/routes/production.js`
  - Web：`src/main.js`、`src/router/index.js`
  - Desktop：`desktop/stability-boot.js` → `desktop/main.js`
- 测试：
  - `node scripts/run-tests.js`
  - 2026-11-23 代客开户/工单软删除基线：2941 tests / 2876 pass / 0 fail / 65 skip
  - 2026-11-19 1.3.13 修复基线：2879 tests / 2814 pass / 0 fail / 65 skip
  - 65 skip = 已删除 Telegram 产品线的可见 quarantine；数据库集成测试实际执行
  - 发布前仍应执行 `./scripts/test-env.sh up`，让 16 个数据库测试实际运行
- 发布：
  - Web：`NODE_ENV=production npm run build`，产物在 `dist/`
  - Desktop：`cd desktop && npm run pack:mac` / `npm run pack:win`
  - 当前 T9 是 exFAT，Electron asar 打包可能生成 `._*` 元数据并触发 asar 完整性错误；正式打包应在 APFS 或 CI 工作区执行
- 配置：
  - `.env.local` / `.env.example`
  - `DATABASE_URL`、`REDIS_URL`、更新签名与翻译通道密钥均由环境变量或远端配置提供
  - 超管 TOTP 默认强制；只有受控迁移窗口才显式设置 `PIX_REQUIRE_ADMIN_TOTP=0`
  - 图片翻译按主账号默认 500 次/天；可用 `PIX_IMAGE_DAILY_LIMIT` 调整（上限 10000）
  - 密码策略：10–128 位，且同时包含字母和数字
- 依赖方：
  - Nginx → `127.0.0.1:3000`
  - `hello-pix.service` → `server/index.js`
  - PostgreSQL 16 / Redis
  - 桌面端 → `/apis/*`
  - Nginx → Node `127.0.0.1:3000`
  - Node → PostgreSQL、Redis、翻译厂商
  - 桌面客户端 → `pixfanyi.com`
  - 管理后台 → `lindufyht.com`

## 健康检查

```bash
curl -fsS http://127.0.0.1:3000/health
curl -fsS http://127.0.0.1:3000/ready
systemctl is-active hello-pix.service
journalctl -u hello-pix.service -n 80 --no-pager
```

期望：服务 `active`，两个接口均返回 `ok:true`。

## 发布检查

```bash
node --check server/index.js
node --test test/tron-address.test.js test/translation-provider.test.js
npm run build
systemctl restart hello-pix.service
curl -fsS http://127.0.0.1:3000/ready
```

## 回滚

- 代码基线：Git 标签 `prod-20261117-security-fix`
- 前端上一版：`/opt/hello-pix/dist.prev-fix-20261117-211202`
- 数据库：`/var/backups/hello-pix/hello_pix-20261117-211203.dump`
- 最新迁移 054（原生计数工单）可回滚：

```bash
node scripts/migrate.js down 1
```

054 的 down 只删除 `count_tickets`、`count_ticket_accounts`、
`count_ticket_fans` 三张新增表，不影响客户、会话、消息、充值或翻译账本。

恢复前端：

```bash
mv /opt/hello-pix/dist /opt/hello-pix/dist.failed
mv /opt/hello-pix/dist.prev-fix-20261117-211202 /opt/hello-pix/dist
```

恢复代码：

```bash
git -C /opt/hello-pix switch prod/20261117-security-fix
systemctl restart hello-pix.service
```

## 备份

- 本机每日备份：`hello-pix-backup.timer`
- 异地每日备份：`hello-pix-offsite-backup.timer`
- 日志：
  - `/var/backups/hello-pix/backup.log`
  - `/var/log/hello-pix/backup-offsite.log`

```bash
systemctl list-timers --all | grep hello-pix
pg_restore --list /var/backups/hello-pix/<dump>
```

## 已知坑

- 服务器 `/opt/hello-pix` 没有 Git remote，`master` 只有两个提交，生产源码长期以未提交文件运行。
- 服务器工作区曾同时包含旧版源码、未提交工单功能和已构建 1.3.6 产物，不能直接把目录当权威源码回灌。
- 线上 Web 源码以 `dist/js/index.b62b54d0.js.map` 的 `sourcesContent` 为准；服务器 `src/` 存在历史漂移。
- 线上 Desktop 源码以 `HelloPix-Setup-1.3.6.exe` 内 `app.asar` 为准。
- T9 使用 exFAT，容易出现 `100644 → 100755` 权限噪声和 `._*` AppleDouble 文件；本仓库已设置 `core.filemode=false`。
- 根 `package.json` 版本仍为 1.2.3，Desktop 为 1.3.6；两者不是同一版本线，不能强行统一。
- 本地 `standalone/telegram*` 在同步前已被删除；相关测试现在按缺失源码显式 skip，恢复产品线后会自动重新启用。
- 压缩请求体已显式拒绝（415）；业务客户端不应发送 `Content-Encoding: gzip/br`。
- `/health` 只是 liveness；部署监控与发布验收必须使用带 DB/Redis/迁移检查的 `/ready`。

## 2026-11-29 1.3.18 隐私与稳定性修复上线

- 发布分支：`release/1.3.18`
- 上线时间：`2026-11-29 00:28 CST`
- 桌面发布记录：Windows x64 #196、macOS x64 #197、macOS arm64 #198
- 1.3.17 的 #193/#194/#195 已停用并保留，安装包继续用于回滚。
- 本次修复聊天正文明文落客户端日志、畸形 Cookie 500、生产同步 scrypt
  阻塞事件循环、撞单提醒 IPC 来源边界和部署模板大小写回归。
- Web bundle：`dist/js/index.660e6034.js`
- 全量测试：`2888 tests / 2803 pass / 0 fail / 85 skipped`
- 客户端产物闸门：`20/20` 通过；macOS ad-hoc 签名与两个 DMG 校验通过。
- 生产 `/ready` 200；畸形 Cookie 实测 401；服务 active，`NRestarts=0`。
- 发布前快照：`/root/hello-pix-release-1.3.18-20261129-002824`
- 详细产物指纹、验收和回滚：`docs/1.3.18-发布与回滚.md`

## 2026-11-18 1.3.12 发布

- 发布分支：`release/1.3.12`
- 版本：Desktop/Web `1.3.12`
- 数据库迁移：`054_count_tickets`
- 生产回滚点：`/root/hello-pix-release-20261118-210956`
- 官网当前：Windows x64、macOS x64、macOS arm64 均为 `1.3.12`
- macOS 产物为 ad-hoc 严格签名，未公证；Windows 未做 Authenticode
- 更新清单使用离线私钥签名并入库，生产服务不常驻 `UPDATE_SIGNING_KEY`
- 图片翻译已正式下线：桌面不再注入界面/桥，IPC 直接拒绝，后端返回 410
- 详细指纹、验收与回滚命令见 `docs/1.3.12-发布与回滚.md`

## 2026-11-18 主机告警消抖

- `certbot.service`：历史上失败过的是已删除域名 `weiersi99`；当前仅保留
  `pixfanyi.com`、`lindufyht.com`、`wame.uk`，三张证书均在 2027-02 到期，
  `certbot renew --dry-run` 全通过。
- `hello-pix-recharge-watcher.service`：TronGrid 单次超时不再立刻把 oneshot
  标 failed；写入的连续失败计数达到 5 次才升级为故障/告警。游标仍不前进，
  上游恢复后会从断点重扫，不丢单。
- `hello-pix-maintenance.service`：增加 `Restart=on-failure` 与 30 秒重试，
  避免部署替换 `scripts/` 的瞬时窗口撞上 timer 后被长时间标 failed。
- `igtk-bot.service`：`Restart=always`，当前 `active`，管理端 `127.0.0.1:18080/login`
  返回 200；告警中的 inactive 是瞬时状态，非当前故障。

## 2026-11-21 计数工单周期归档与对账分享

- 分支：`maint/20261121-count-dedup-scope`
- 迁移：`060_count_ticket_share_cycles`
- 新增工单周期：重置时历史事件保留，当前客户转底库，新周期重新统计。
- 新增只读分享页：`#/share/count/:token`，token 只存 SHA-256，密码只存 scrypt。
- 新增指标：今日/本周期重粉、今日疑似老粉、累计底库命中。
- 发布前迁移快照与数据库 dump 仍按发布流程单独创建。
- 回滚：`node scripts/migrate.js down 1`。`060.down` 有意保留
  `count_ticket_fans.cycle_no`，避免抹掉跨周期历史；精确恢复旧口径需数据库快照。
- 验证：计数测试 12/12；全量 2896 tests / 2831 pass / 0 fail / 65 known skips；
  `npm run build` 通过；真实 HTTP 与浏览器分享页冒烟通过。

### 2026-11-22 生产发布

- 发布提交：`7478d04`
- 上线时间：`2026-11-22 03:32:46 CST`
- 迁移：`060_count_ticket_share_cycles`
- 生产备份：`/root/hello-pix-release-count-cycles-20261122-033227`
- 数据库 dump SHA-256：
  `35d00ea2ba414778b4f8280b5606f53743fc8548f35f3cfc9380d097a8456d5b`
- 发布前源码 SHA-256：
  `38f817079363fbe5622ea2ea64d274997cd92a9d01cd2f8bcf1579744d34e2a8`
- 生产 `server/index.js` 与本机一致：
  `cc2baeaaaaab010d5e822c72462571e8e300aacb9b91ec5da37170dae9ffb738`
- 生产前端 bundle：`dist/js/index.929b208d.js`
- 真实生产冒烟：错误分享密码 `403`，正确密码 `200`，旧周期 1 条进粉，
  周期归档后新周期 0 条、底库新增 1 条；临时商户与客户已自动清理。
- 观察：公网 `/ready` 连续 6 次 200；`hello-pix` active、`NRestarts=0`、
  发布后 HTTP 5xx 为 0；磁盘 25%。

## 2026-11-22 Hello Pix Signal 独立客户端上架

- 版本：`8.39.0-alpha.1`（未签名测试版）
- 发布记录：
  - `#184` macOS arm64
  - `#185` macOS x64
  - `#186` Windows x64 portable ZIP
- 下载目录：`/opt/hello-pix/downloads/`
- SHA 清单：`/opt/hello-pix/downloads/SHA256SUMS`
- 发布前快照：`/root/hello-pix-release-signal-20261122-045943`
- 数据库快照 SHA-256：
  `968bf3c4ff450f25c7ef3c0e149c2de8c5f139b3ee686e4de3e29cca08729e5f`
- 官网已验证：
  - 主下载按钮仍指向 Hello Pix `1.3.14`
  - “其他版本”展示 Signal 的 Windows x64、macOS x64、macOS arm64
  - `/apis/site/info` 返回三条 `standalone + app=signal`
  - 三个公网下载地址与 SHA256SUMS 均返回 200
- 代码修正：
  - 独立包不进入主客户端 `primaryDownloads`
  - `core.siteInfo().clientDownloads.*` 排除 standalone/counter
  - `client-catalog` 增加 Signal standalone-only 应用
- 未完成：Apple/Windows 数字签名、Apple 公证、Windows 真机测试、NSIS 安装器。

## 2026-11-15 修复记录

- 生产依赖升级：`body-parser@2.4.0`、`proxy-addr@2.0.8`、
  `follow-redirects@1.16.3`、`source-map-js@1.2.2`、
  `brace-expansion@5.0.13`；Desktop `undici@6.29.1`。
- 代理应用失败不再被吞掉：`setProxy()` rejection 会阻止页面加载并回滚设置。
- 用户工单创建/回复修正 Axios `response.data` 解包；管理端分页、时间字段和
  消息/状态事务已修复。
- 超管 TOTP 改为默认强制；密码策略收紧；macOS 更新改为暂存、校验、原子替换，
  副本清理改为移入废纸篓。
- 图片翻译增加服务端内容锁、10 分钟结果缓存和主账号日成本上限；本地缓存加入
  账号/引擎边界。
- Web 生产构建通过，hash `505d491d5fddb296`；Desktop renderer 冒烟
  `VERIFY_OK`；真实 Electron 代理机制 26 项全部通过（公网代理项按未配置跳过）。

## 本次同步回滚点

- 本地完整快照：
  `../_同步快照/皮克斯多开翻译软件-local-before-sync-20261115-123119`
- 线上源码快照（服务器）：
  `/root/hello-pix-source-before-local-sync-20261116-013207.tar.gz`
- 线上快照 SHA-256：
  `2dc44991ba6ad4c0349dd47fa2c9561e1c3ee41915034c488f866a0d421c1da6`
- Git 工作分支：`maint/20261115-sync-online`

## 2026-11-15 部署记录

- 发布前备份：
  - 源码：`/root/hello-pix-source-before-deploy-20261116-044740.tar.gz`
  - 数据库：`/root/hello-pix-db-before-deploy-20261116-044740.dump`
- 初始发布在重启阶段发现 `server/ migrations/ scripts/` 目录权限为 `700 root:root`，
  服务用户无法遍历目录，短暂出现 502；已现场修正为目录 `755` 并恢复服务。
  根因已修进 `deploy/remote-deploy.sh`，并新增目录权限回归测试。
- 当前线上版本：`server/index.js` 与本地 SHA-256 一致，
  `body-parser@2.4.0`、`proxy-addr@2.0.8`，`/ready` 返回
  `postgres:true / redis:true`，首页/超管页均 200，未登录超管 API 返回 401。
- 当前仍保留 `$APP/.bak` 与 `.node_modules-before-deploy-20261116-044740`
  作为短期回滚副本；确认稳定后再删除。

## 桌面 1.3.7 发布

- `desktop/package.json` 与 lockfile 已升到 `1.3.7`。
- 三平台安装包已在 APFS 临时目录完成构建并通过 asar 验收：
  - Windows x64：`HelloPix-Setup-1.3.7.exe`
  - macOS x64：`Hello Pix-1.3.7.dmg`
  - macOS arm64：`Hello Pix-1.3.7-arm64.dmg`
- 临时构建目录：`/tmp/hello-pix-desktop-1.3.7.JPorZ9/desktop/release`
- 本地归档：`/Users/dongni/Desktop/HelloPix-1.3.7-已发布-用户授权未签名`
- 用户于 2026-11-15 明确授权发布未签名版本；三份包已上传到
  `/opt/hello-pix/downloads/`，发布记录 #157–#159 已启用，旧桌面版本记录已禁用。
- 官网和自动更新现在三平台都指向 1.3.7；更新清单带 Ed25519 服务端签名，
  但安装包本身仍是：
  - macOS ad-hoc、无公证；
  - Windows 无 Authenticode 签名。
- 发布前数据库快照：
  `/root/hello-pix-db-before-1.3.7-release-20261116-051400.dump`

## 桌面 1.3.8 发布

- 新增「导入语音」：外部音频经虚拟麦克风走 WhatsApp 原生录音链路，发送为
  真正的 PTT，而不是普通音频文件。
- 真机使用 25.7535 秒 OGG/Opus 原文件验证，WhatsApp 测试聊天中显示波形与
  `0:25`；未向联系人发送测试消息。
- 全量测试 `2533` 通过、`0` 失败、`81` 跳过。
- 三平台产物：Windows 安装版/免安装版、macOS x64、macOS arm64；三个
  `app.asar` 均通过 `verify-preload-load` 20/20。
- 本地已发布归档：
  `/Users/dongni/Desktop/HelloPix-1.3.8-已发布-用户授权未签名`
- 临时构建目录：`/tmp/hello-pix-desktop-1.3.8.NaE2AM/desktop/release`
- Windows 仍未 Authenticode 签名；macOS 为 ad-hoc、无公证。继续沿用用户
  2026-11-15 的未签名发布授权。
- 四份文件已上传至 `/opt/hello-pix/downloads/`；Windows 安装版、macOS x64、
  macOS arm64 发布记录 #160–#162 已启用，1.3.7 三条旧记录已停用。
- `/apis/site/info` 已确认把三平台下载地址都指向 1.3.8；三份更新清单均用
  Ed25519 现签现发，并已用客户端内置公钥逐一验签通过。
- 发布前数据库快照：
  `/root/hello-pix-db-before-1.3.8-release-20261116-065737.dump`
  SHA-256：
  `5c6ae04125226b5c69614865a23e6be9490af0fd7782624cb24e09bc3fb39494`

## 2026-11-15 快速语音直发 PTT（开发分支，未发布）

- 分支：`maint/20261115-whatsapp-direct-ptt`
- 桌面版本：`1.3.9`（尚未发布）
- 回滚快照：`/tmp/hello-pix-direct-ptt-before-20261115/source`
- 工作区补丁快照：`/tmp/hello-pix-direct-ptt-before-20261115/worktree-before.patch`
- 回滚命令：`bash /tmp/hello-pix-direct-ptt-before-20261115/rollback.sh`
- 新增「快速语音」入口：外部音频 → OGG/Opus → 64 字节波形 → WhatsApp
  `WAWebPrepRawMedia.prepRawMedia({ isPtt: true })` → `prep.sendToChat`。
- 不依赖固定模块号：优先走当前 Meta `requireLazy`，同时保留旧 Webpack
  按能力发现路径；任一模块缺失都失败关闭。
- 真机验收（账号分区副本、只发给自己的聊天）：
  - 1 秒语音成功，客户侧原生语音气泡显示账号头像与 `0:01`；
  - 25.7535 秒语音成功，显示原生波形与 `0:25`；
  - 25.7535 秒 WASM Opus 编码约 0.2 秒，解码+编码+WhatsApp 确认约 2.08 秒。
- 自动化：
  - 定向测试 `voice-note-direct-ptt + voice-opus-encode`：11/11；
  - 真实 Electron 跨隔离桥验证：`WHATSAPP_DIRECT_PTT_VERIFY_OK`。
  - 全量回归：2631 tests / 2550 pass / 0 fail / 81 已知跳过。
  - 更新器专项：30/30；真实挂载 DMG 的 cleanup 验证通过。
- 本地三平台构建（未上传）：
  - macOS：`/tmp/hello-pix-mac-crashfix.n7kTbv`
    - x64 DMG SHA-256：
      `c2e45cfd98e165a69823e53b67e4943167c8a81de03b4ca6dceab1553df479ca`
    - arm64 DMG SHA-256：
      `dd597b1358f3e219e7c5afd84432216fc498c9fc52febe9251d5c4bc7fc29416`
  - Windows：`/tmp/hello-pix-win-crashfix.bRhgaf`
    - 安装版 SHA-256：
      `7a229e9f8728436ea35b52cdfd3ec0647d66ba0e0da87c6d1da03eec53a7d17b`
    - 免安装版 SHA-256：
      `9f669b8b9ef9cb8adde68b4744938774373954a9f42f69aed0da9b2477a0072d`
  - 三个平台 `app.asar` 均为：
    `d1fd58e82aaba2b2691fb63e20eda9ac41bd11a9f9d0f1ac40b873938f0ff978`
  - `verify-preload-load`：三平台均 20/20。
- 编码器使用 `opus-recorder@8.0.5`（MIT）内置的 libopus/speexDSP WASM，
  不再随安装包分发含 `--enable-gpl --enable-nonfree` 的原生 FFmpeg。

## 2026-11-15 macOS 更新崩溃修复

- 崩溃现象：从临时挂载卷启动 1.3.8，dyld 报
  `Library not loaded: ...Electron Framework`，底层 Framework 读取
  `Input/output error`。
- 根因链：
  1. 1.3.6 更新器先删除 `/Applications/Hello Pix.app`，再 `ditto` 新版；
  2. 复制失败后回退到 `shell.openPath(temp/HelloPix-*.dmg)`；
  3. 多开进程共用同一 temp 更新目录，下一次启动的 cleanup 删掉仍被挂载的
     DMG 底层文件；
  4. 用户从已损坏的挂载卷启动 App，Electron Framework 无法按需读取。
- 修复：
  - 自动替换先复制到同级暂存 `.app`，校验后才原子替换旧包；
  - 每个下载创建 PID 锁，其他存活实例和 cleanup 不得删除；
  - cleanup 调用 `hdiutil info`，仍在挂载的 DMG 一律保留；查询失败也保留；
  - 自动安装失败时，先把已验证 DMG 复制到 `Downloads` 并核对 sha256，
    再交给 Finder，绝不直接打开 temp 文件。
- 验证：
  - 更新器专项 30/30；
  - 真实挂载官方 DMG 后执行 cleanup，挂载中的文件保留、未挂载旧包删除；
  - 修复包已安装到 `/Applications/Hello Pix.app`，冷启动日志：
    `启动 Hello Pix v1.3.9 · darwin arm64 · electron 33.4.11`。

## 2026-11-15 桌面 1.3.9 语音入口与真实波形发布

- 分支：`maint/20261115-whatsapp-direct-ptt`
- 根因与修复：
  - `translate:pageScripts` 守卫把 IPC event 当成 WebContents，导致脚本 URL
    始终为 `null`；改为使用 `event.sender`；
  - `pix://` 特权 scheme 在 `app.whenReady()` 后才注册，`bypassCSP` 不生效；
    改为模块加载阶段、ready 之前注册；
  - 同一 partition 重复补挂协议改为幂等，协议日志缺少 logger 时 fail-safe；
  - 「导入语音」和音频拖入不再走会产生空白波形的虚拟麦克风链路，统一委托
    给直接 PTT：真实幅度生成 64 字节 waveform，再调用
    `prepRawMedia({ isPtt: true })` / `prep.sendToChat()`。
- 真机验收（macOS arm64，只发到自己的 Message yourself 聊天）：
  - 21:32「快速语音」、21:44「导入语音」均显示账号头像、原生波形和 `0:02`；
  - 未向客户或联系人发送测试语音；
  - 1.3.8 历史 0:25 语音若元数据为空，WhatsApp 不会追溯重绘，这是历史数据。
- 自动化：
  - 全量：2637 tests / 2556 pass / 0 fail / 81 skipped；
  - 81 skip 含 16 个缺 PostgreSQL/Redis 的集成测试和 65 个已删除 Telegram
    独立客户端 quarantine；
  - 三平台 `verify-preload-load`：均 20/20；
  - 三平台 `app.asar` 同哈希：
    `3d17806ff29f0ef9d5ff4fc90a17aefe5a4cc63e74c307724c30d32bc7dd5b97`。
- 最终构建目录：`/tmp/hello-pix-final-waveform-1.3.9.Jfnc8C`
- 本地发布归档：
  `/Users/dongni/Desktop/HelloPix-1.3.9-已发布-用户授权未签名`
- 产物 SHA-256：
  - macOS x64：
    `fc936554254e86b1c0ccac2811cfd04524439fce18e428fb16738bbdb350a02b`
  - macOS arm64：
    `118338f23fe3630d843271c9bf34cedf034f6907bd02bf60362ae3ec1850e311`
  - Windows 安装版：
    `eccc7ca3ff906cd015f484a122ffe585a4c22a05bcd70494e923a3a7934bc228`
  - Windows 免安装版：
    `50b0e1d9b5850f39d875019cbffb93f22dee66f738e7d69439600d9a07b7f030`
- 线上：
  - 四份文件：`/opt/hello-pix/downloads/`；
  - 发布记录：Windows #166、macOS x64 #167、macOS arm64 #168；
  - 1.3.8 三条旧记录已停用；
  - `/apis/site/info` 与官网下载均指向 1.3.9；
  - 三平台更新清单已用 Ed25519 现签，并用客户端内置公钥逐一验签通过。
- 发布前数据库快照：
  `/root/hello-pix-db-before-1.3.9-waveform-20261116-105055.dump`
  文件 SHA-256：
  `2a1d909e0cafaef05a6e4730ee46b5299742dcaa93ea229d353384578f3fe3e3`
- 回滚：
  - 发布 SQL：`deploy/register-client-1.3.9.sql`
  - 将 1.3.9 三条记录置 `enabled=false`，把 1.3.8 #160–#162 置回
    `enabled=true`，恢复 1.3.8 公告；
  - 安装包 1.3.8 与 1.3.9 均保留，不需要删除文件。

## 2026-11-16 停用 jfbaibaox.com

- 现象：`jfbaibaox.com` / `www.jfbaibaox.com` 仍返回 Hello Pix 官网。
- 根因：Cloudflare 仍把域名流量送到源站，但 Nginx 没有该域名的虚拟主机，
  请求落入默认 server，因此暴露了同一套前端。
- 修复：新增 `/etc/nginx/conf.d/00-jfbaibaox-deny.conf`，对裸域名和 `www`
  同时处理 HTTP/HTTPS，不代理应用，直接返回 `410 Gone` 与
  `Cache-Control: no-store`。
- 仓库配置：`deploy/nginx/deny-jfbaibaox.com.conf`
- 回归测试：`test/nginx-domain-shutdown.test.js`
- 上线验证：
  - `http://jfbaibaox.com/` → 410
  - `https://jfbaibaox.com/` → 410
  - `https://www.jfbaibaox.com/` → 410
  - `https://jfbaibaox.com/apis/site/info` → 410
  - `https://pixfanyi.com/` → 200
  - `https://pixfanyi.com/apis/site/info` → 200
  - `https://lindufyht.com/` → 200
- Nginx 配置检查：`nginx -t` 成功；热加载后 `nginx` 服务 active。
- 全量回归：2640 tests / 2559 pass / 0 fail / 81 skipped。
- 回滚快照：
  `/root/nginx-before-jfbaibaox-shutdown-20261116-214706.tar.gz`
  SHA-256：
  `449112c408dbc2b318da515e156bc6825c456e4502b1dc3fa3944254fcbcb396`
- 回滚命令：
  `rm /etc/nginx/conf.d/00-jfbaibaox-deny.conf && nginx -t && systemctl reload nginx`
- 边界：域名 DNS 仍存在于 Cloudflare；当前是在源站将其彻底关闭为 410。
  若要从 DNS 层删除，需要 Cloudflare/域名注册商账户权限。

## 2026-11-16 WhatsApp 进粉计数内嵌（开发分支，未上线）

- 分支：`maint/20261115-whatsapp-direct-ptt`
- 桌面版本：仍为 `1.3.9`，本次构建只用于本地验收，尚未上传或发布。
- 产品口径：不进旧计数 EXE、不使用邀请码；复用 Hello Pix 登录 / 设备绑定 /
  WhatsApp 多开实例。全局重粉限定在同一 Hello Pix 主账号，跨设备、跨子账号。
- 数据库：新增 `053_counter_integration.js`，包含计数账号、进粉事实、进粉工单、
  工单时间线四张表，`down` 可删除。
- 事件链：WhatsApp 页面世界观察 `WAWebMsgCollection.MsgCollection` →
  客页固定通道 → 主进程本地 outbox → `/counter/inbound`。
- 实时口径：新粉 / 重粉同事务创建唯一自动工单；主进程成功后推送
  `counter:updated`，进粉中心立即刷新 KPI 与流水。
- 断网口径：事件先写入 `counter-outbox.json`，同消息 ID 指数退避重放；
  关闭实例会排队归档，待传事件成功后才归档，避免旧事件重新激活账号。
- 历史口径：关闭或删除最后一个计数实例后，当前汇总归零；历史流水和工单保留，
  进粉中心可用“包含已归档账号”查看。
- 原生界面：新增“进粉中心”，含实时总览、进粉流水、重粉库、自动工单、
  计数账号开关；旧的隐藏 `127.0.0.1:8080` 平台入口已移除。
- 验证：
  - 全量 `2674 tests / 2593 pass / 0 fail / 81 skip`；
  - 81 skip 含 16 个缺 PostgreSQL/Redis、65 个已删除 Telegram quarantine；
  - 定向进粉 / IPC / renderer 回归 `102/102`；
  - Web 生产构建通过；
  - Mac arm64、Mac x64、Windows x64 安装包均构建成功；
  - 三平台 `app.asar` 同哈希：
    `f1589ed32526b2dbd21ecef7ec9ce75ea5cebcaaaa10c753b8d6952b5f8ca8f5`；
  - 三平台 `verify-preload-load` 均 `20/20`；
  - 真实 Electron 渲染截图：
    `/tmp/hello-pix-counter-dark.png`、
    `/tmp/hello-pix-counter-light.png`、
    `/tmp/hello-pix-counter-narrow.png`。
- 本地构建：
  - Mac arm64：`/tmp/hello-pix-counter-release-mac-20261116-100805`
  - Mac x64：`/tmp/hello-pix-counter-release-mac-x64-20261116-101130`
  - Windows x64：`/tmp/hello-pix-counter-release-win-20261116-101055`
- 本次集成补丁快照：
  `/tmp/hello-pix-counter-integration-after-20261116-101312.tar.gz`
  SHA-256：
  `ad5273c9332931a3f83481e316d8ea56a9f2d6846e579975d13d499f356bc8b7`
- 上线前阻塞：
  - 工单与语音改动必须先在隔离 PostgreSQL/Redis 环境跑完整回归；
  - 当前 macOS 为 ad-hoc / 无公证，Windows 未 Authenticode 签名。
- 构建坑：T9/exFAT 上直接写 `desktop/release` 会触发 asar 头解析异常；
  本次改为 `--config.directories.output=/tmp/...` 后成功。正式构建继续使用
  APFS 或 CI 工作区。

## 2026-11-19 原生计数工单完整性修复（1.3.13，已上线）

- 分支：`maint/20261119-count-ticket-integrity`
- 桌面版本：`1.3.13`
- 只接受账号绑定之后、真实到达的入站消息：
  - 打开会话、出向消息、绑定前历史、未来时间均不计粉。
  - 客户端与新账本记录 `event_type=message / direction=in`。
- 乱序补扫按真实 `event_at` 重排，最早事件始终为新粉。
- 客户合并先递归解析最终根客户，再统一搬迁全部后代；已合并客户不能形成中间链。
- 新增 `customer_merge_audits`，合并前快照计数粉丝、归属、撞单和身份事件。
- 删除商户快照补入计数工单、绑定账号和进粉账本。
- 绑定账号必须是客户端已经上报过的 `accountKey`，页面不再允许手填。
- 页码增加百万级安全上限；重复绑定不会重置计数起点。
- 迁移：`055_count_ticket_integrity.js`，已实测 `up -> down -> up`。
- 验证：
  - 全量：`2879 tests / 2814 pass / 0 fail / 65 skip`
  - Web 生产构建、renderer `VERIFY_OK`
  - 真 Electron：`VOICE_IMPORT_VERIFY_OK`、`WHATSAPP_DIRECT_PTT_VERIFY_OK`
  - 死引用：309 文件，0 悬空、0 未使用 import
- 已上传官网并启用三平台 1.3.13；生产已执行迁移 055。
- 生产真实 API 验收：基础版 403；打开会话和出向消息不计粉；
  绑定同分钟内有效入站消息计为新粉。
- 发布回滚点：`/root/hello-pix-release-1.3.13-20261119-211143`
- 绑定边界热修补文件备份：
  `/root/hello-pix-hotfix-count-binding-20261119-082130`

## 2026-11-21 计数工单查重范围（开发完成，待发布）

- 分支：`maint/20261121-count-dedup-scope`
- 迁移：`056_count_ticket_dedup_scope`
- 新工单支持三种口径：
  - `merchant`：同商户、同应用的全部工单一起查重；存量工单默认此值，
    保持 1.3.14 行为。
  - `ticket`：只看当前工单。
  - `linked`：只看当前工单和人工选择的同商户、同应用工单。
- 判定键仍是统一客户身份或平台 `peerKey`，业务边界固定为
  `user_id + platform`。同一客户进入其它商户或其它应用不会被算作重粉。
- 指定关联是单向关系：A 关联 B 时，A 可用 B 的历史判断重粉，但不会反向
  改写 B 自己的新粉口径。
- 已有进粉记录后，查重范围、关联工单和计数应用均锁定；旧前端更新标题时
  漏传新字段会保留原值，不会误切回默认口径。
- 并发入口增加 PostgreSQL transaction advisory lock；乱序补扫与客户合并
  统一调用 `count_ticket_first_fan_id(...)` 重排，避免并发双新粉和跨桶改写。
- 商户端列表、详情、新建/编辑弹窗显示查重范围；可按应用加载可关联工单。
  超管只读页同步显示口径。Mock 同步支持企业账号权益和新接口。
- 商户删除存档增加 `count_ticket_dedup_links`；删除确认与快照都保留关联。
- 验证：
  - 真库定向 `count-tickets + merchant-purge + database.integration`：
    `19 tests / 19 pass / 0 fail`。
  - 全量：`2887 tests / 2822 pass / 0 fail / 65 skip`；
    65 skip 均为已移除 Telegram 产品线的已知 quarantine。
  - Web 生产构建通过，产物入口 `js/index.177c97d7.js`。
  - Desktop source preload/guest 验证 `19/19`。
  - 本地真实页面：企业账号可进入计数工单，弹窗显示三种范围，
    “指定关联工单”能加载现有工单，页面无白屏、无自动退出登录。
- 回滚：

```bash
git revert 5cd5597
# 构建并切回旧代码后，再执行：
node scripts/migrate.js down 1
```

  056 down 删除 `count_ticket_dedup_links`、`dedup_scope` 和查重函数；
  不删除工单、账号绑定或进粉账本。回滚后代码恢复为按平台全局查重。
- 尚未部署生产；没有新增外部依赖、计费调用或密钥。

## 2026-11-21 计数工单命名分组与底库（开发完成，待发布）

- 迁移：`057_count_ticket_groups_base`
- 命名分组：
  - 新增 `count_ticket_groups`，分组按 `user_id + platform` 隔离。
  - 工单新增可选 `group_id`；同一应用下分组名不区分大小写，不能重复。
  - 查重范围新增 `group`，只比较当前分组内、同商户、同应用的工单。
  - 分组下仍有工单时禁止删除。
- 底库：
  - 新增 `count_ticket_base_batches` 与 `count_ticket_base_entries`。
  - 工单新增 `dedup_base_enabled`；底库按 `user_id + platform + peer_key` 唯一。
  - 导入支持 `用户名----昵称----来源`，也兼容 Tab/逗号单行格式和 CSV 表头。
  - 前端单次 250 行分批提交，服务端单批最多 1000 行，避开全局 256KB 请求体限制。
  - 底库命中记为 `repeat_type=base`；`base_matched` 单独持久化，客户合并和乱序
    重排不会把底库重粉错误改成新粉。
  - 清空底库不删除历史进粉事实。
- 工单已有进粉后，分组、底库开关、查重范围、关联工单和计数应用均锁定。
- 商户删除计划直接清理关联、进粉、账号、工单、底库、批次和分组，避免分组
  `RESTRICT` 外键堵住删商户。
- 验证：
  - 真库定向 `count-tickets + merchant-purge`：`18/18`。
  - 全量：`2887 tests / 2822 pass / 0 fail / 65 known skips`。
  - 迁移 `057 up -> down -> up` 通过。
  - Web 生产构建通过：`js/index.0a25c88c.js`。
  - Desktop source preload/guest：`19/19`。
  - 死引用/未使用 import：`0/0`。
  - 本地真实页面：创建命名分组成功；底库粘贴导入成功，统计、批次和明细
    立即刷新，无白屏或退出登录。
- 回滚：

```bash
# 先构建并部署回上一提交，再执行：
node scripts/migrate.js down 1
```

  057 down 删除分组、底库、`group_id`、`dedup_base_enabled`、`repeat_type`、
  `base_matched`，并恢复 056 的查重函数；不删除历史进粉账本。
- 没有新增外部依赖、计费调用或密钥；尚未部署生产。

## 2026-11-22 计数工单查重范围/分组/底库正式上线

- 生产分支提交：
  - `7e1c48a`：可配置查重范围、命名分组、底库导入与去重。
  - `530f86d`：修复第三方 Cloudflare Insights 失败被启动守卫误判为整站
    加载失败的问题；启动错误页现在只由同源业务资源失败触发。
- 生产迁移：`056_count_ticket_dedup_scope`、`057_count_ticket_groups_base`
  均已执行。
- 发布前备份：
  `/root/hello-pix-release-count-dedup-20261122-022231`
  - 源码归档 SHA-256：
    `760448a693e90950b13b3364199256e3aa1b284dd747597ec99d0b3596b41125`
  - PostgreSQL dump SHA-256：
    `ba02cbd3d37d0e524a866bb02a245426fcf3346a7153318bb316c3a9e6ab776e`
- 线上产物：
  - Web bundle：`dist/js/index.4d7754a8.js`
  - Web bundle SHA-256：
    `40bcecd807c4f8751128b5d33eba38b87fc5e49644558c3143ea20163ea3df44`
  - `dist/boot-guard.js` SHA-256：
    `def27faf798b30c4b55c103ee3bdc69f98d0eb39580afa7072fb94c516661ace`
- 上线验收：
  - `hello-pix.service`：active。
  - `/ready`：PostgreSQL true、Redis true。
  - `systemctl --failed`：空。
  - 重启后错误日志：0。
  - 公网 `/index.html` 已加载 `index.4d7754a8.js`。
  - 公网 login 页真实渲染成功，不再出现 BOOT ERROR。
  - 计数工单新增接口未登录均返回 401，不泄露数据。
  - 全量：`2887 tests / 2822 pass / 0 fail / 65 known skips`。
- 代码回滚命令：

```bash
tar -C /opt/hello-pix \
  -xzf /root/hello-pix-release-count-dedup-20261122-022231/source-before-count-dedup.tar.gz
systemctl restart hello-pix.service
curl -fsS http://127.0.0.1:3000/ready
```

  056/057 均为新增表、列、索引和函数；旧代码可在新结构上运行，因此常规代码
  回滚不需要先恢复数据库。只有确认数据损坏时才使用上述数据库 dump 全量恢复。

## 2026-11-22 Signal Desktop 翻译对接（开发完成，超管可配置）

- 迁移：`058_signal_translation_events`、`059_signal_integration_settings`
- 服务端接口：
  - `POST /apis/v1/translate`：独立 Bearer、`Idempotency-Key` 必填、
    复用现有字符预留/结算与翻译通道。
  - `POST /apis/integrations/signal/workorder-events`：独立 Bearer，
    接收 `translation.completed` 脱敏事件。
- 事件落库只包含生命周期、长度、Provider、模型、状态、原因和可选 HMAC；
  不收原文、译文、联系人信息或服务令牌。`eventId` 唯一约束保证 Webhook 幂等。
- 默认 `PIX_SIGNAL_WORKORDER_MODE=failures`：仅翻译失败建工单；
  `all` 为所有唯一事件建单，`ledger` 只记录事件。
- 自动工单分类固定 `translation`，系统消息只写审计字段；不泄露聊天正文。
- 服务端配置名：
  - `PIX_SIGNAL_API_TOKEN`
  - `PIX_SIGNAL_EVENT_TOKEN`
  - `PIX_SIGNAL_ACCOUNT_USERNAME`
  - `PIX_SIGNAL_TRANSLATE_ENGINE`（可选）
  - `PIX_SIGNAL_WORKORDER_MODE`
- 超管后台「系统 → Signal 对接」可直接：
  - 选择计费商户主账号；
  - 选择该商户当前可用且已接通的通道；
  - 开关对接；
  - 设置失败建单/全部建单/只记事件；
  - 生成并轮换 API Token 与事件 Token。
- Token 数据库只保存 SHA-256 和短前缀，完整 Token 只在生成响应显示一次。
  保存配置属于高危操作，要求超管当场二次认证并写审计。
- 数据库配置保存后优先于环境变量；环境变量保留为应急回退。
- Signal Desktop 工作区：
  `/Users/lingjie/Documents/Codex/2026-11-21/new-chat/work/Signal-Desktop-main`
  - 新增 `TranslationSoftwareProvider.std.ts`
  - ProviderRegistry 新增 `translation-software`
  - 调用 `/apis/v1/translate`，Bearer Token 与 `messageId` 幂等键均来自主进程配置。
  - 未修改消息渲染、Signal Protocol、libsignal 或数据库结构。
- 验证：
  - 服务端全量：`2893 tests / 2828 pass / 0 fail / 65 known skips`。
  - Signal `tsc --noEmit` 通过。
  - Signal Provider + EventReporter：`5 passing`。
  - 本地 persistent HTTP 冒烟：错误 Token 返回稳定 `auth-failed`；
    非法 JSON 返回稳定 `invalid-request`；路由不要求网页 Cookie/CSRF。
  - 迁移 `058/059 up -> down -> up` 通过。
  - 死引用/未使用 import：`0/0`。
- 发布后由超管在页面选择生产商户并生成 Token；Token 不进入仓库、Markdown
  或聊天记录，保存到 Signal 主进程安全存储。

## 2026-11-23 计数工单目标设置退役上线

- 发布提交：`87bf530 feat(count-tickets): retire target settings`
- 上线时间：`2026-11-23 21:34 CST`
- 商户计数工单删除“单日 / 总目标”列表列和编辑字段。
- 前端不再提交目标参数；服务端忽略旧参数；创建/编辑/列表 SQL 不再读写
  `day_target` / `total_target`。
- 数据库旧列保留兼容，历史值不清空，后续编辑不再更新；无数据库迁移。
- 发布前快照：
  `/root/hello-pix-release-retire-count-targets-20261123-213330`
  - 源码归档 SHA-256：
    `c23f8b71b26e79ef97f2292203a0d06f5a8c05b25587c3bc1d7fc51ca3f19008`
  - PostgreSQL dump SHA-256：
    `53a242c4399c026fe9e272f03ddbdf6d67436daa4a42963478571126d6a3bd0f`
- 线上 Web bundle：`dist/js/index.de3c1bfc.js`
  - SHA-256：
    `4cbadab2270684031d8b378fbfaf27eae7a21e1bfac49199d3a3dbe9b25287de`
- 验收：
  - `hello-pix.service` active，`NRestarts=0`，`failed=0`。
  - `/ready` 连续 6 次 200，PostgreSQL/Redis 均 true。
  - 公网首页与超管域名首页 200。
  - 公网 bundle 与服务端哈希一致。
  - 未登录 `/apis/count-tickets` 返回 401。
  - 线上 dist 与计数 SQL 的目标字段命中均为 0。
  - 发布后近 10 分钟错误日志 0。
  - 全量：`2866 tests / 2781 pass / 0 fail / 85 known skips`。
- 详细改动、验收与回滚：
  `docs/计数工单目标设置退役-发布与回滚.md`

## 2026-11-24 代客开户与计数工单删除上线

- 上线时间：`2026-11-24 05:00:49 CST`（主人本地时间为 2026-11-23）
- 超管“新建商户”改为“代客开户”，用户无需自行注册。
- 开户前强制加载套餐，并校验账号、套餐和 10 位字母+数字密码。
- 编辑商户可继续由超管修改套餐、到期时间、子账号额度和基础资料。
- 连续 `428` 只显示一个管理员密码确认框，保存按钮防连点。
- 计数工单新增软删除：列表、详情、自动计粉和分享立即失效，历史进粉保留，
  已删除工单不再参与后续查重。
- 迁移：`061_count_ticket_soft_delete`
- 前端：`dist/js/index.ddcc0ee2.js`
  - SHA-256：
    `6eac8ae0b916ef0ba093622f6fc261e35efe11ed3156ba84c23d378b6da70423`
- 验证：
  - 全量：`2941 tests / 2876 pass / 0 fail / 65 known skips`
  - 真实 PostgreSQL 计数测试 `13/13`。
  - 迁移完成 `up -> down -> up`。
  - 公网 `/ready` 连续 6 次 200；两个域名首页 200。
  - 发布前后商户、工单、进粉、账号和超管条数不变。
  - 切换瞬间同客户端两条请求出现 502，同秒自动重试成 200，之后无新增 5xx。
- 发布前快照：
  `/root/hello-pix-release-admin-count-delete-20261124-050007`
- 旧前端回滚目录：
  `/opt/hello-pix/dist.pre-admin-count-delete-20261124-050048`
- 详细回滚：
  `docs/2026-11-24-代客开户与工单删除-发布与回滚.md`

## 2026-11-23 Hello Pix 1.3.17 桌面发布

- 发布提交：`b46d7a0 chore(release): prepare 1.3.17`
- 图片修复提交：`6e79740 fix(desktop): harden image copy and save`
- 上线时间：`2026-11-24 04:41 CST`（主人本地时间为 2026-11-23）
- 根因：Electron 45 已删除 `clipboard.writeImage/readImage`；旧调用直接报
  `electron.clipboard.writeImage is not a function`。
- 修复：改用 `ClipboardItem + clipboard.write` 并保留旧版兼容分支；复制后
  校验 `clipboard.has('image/png')`，另存为校验真实落盘结果。
- 图片链路补齐 Shadow DOM、Canvas、CSS 背景图、空 `srcURL` 回退，以及
  WebP/AVIF 页面转 PNG；复制与保存均有成功/失败提示。
- 生产记录：#193 Windows x64、#194 macOS x64、#195 macOS arm64。
- 1.3.16 的 #190/#191/#192 已停用；官网、自动更新和公告切到 1.3.17。
- GitHub Release：
  `https://github.com/lingjie628-max/hellopix-translator/releases/tag/v1.3.17`
- 安装包 SHA256：
  - arm64 DMG：
    `d1975e11fb59446089a973e3c6a6e941d47000783e738d7f48bebc6cef458a59`
  - x64 DMG：
    `be985ea3f66333acec2b280682c07ebcd05faee55dd8339d689b95583c01bf4d`
  - Windows 安装版：
    `2fe0356b8866cf1a4f0f2a9aa31b1831993da412598d654a1b6b3ab6e2f0d804`
- 验收：
  - 全量：`2874 tests / 2789 pass / 0 fail / 85 known skips`。
  - 图片复制/右键定向测试 `30/30`。
  - 真实打包版复制 PNG 到 macOS 剪贴板并读回 `1024 x 1024`。
  - macOS 签名、DMG 完整性、Windows 构建及三平台 `app.asar` 检查通过。
  - 三份生产更新清单客户端公钥验签通过。
  - 公网 `site/info` 返回三条 1.3.17，三个下载 URL 均 HTTP 206 且长度一致。
  - `/ready` 连续 6 次 200；官网和后台首页 200。
  - 发布后 Nginx 5xx 为 0，应用 error 日志为 0。
- 发布前快照：
  `/root/hello-pix-release-1.3.17-20261124-044145`
- 详细回滚：
  `docs/1.3.17-发布与回滚.md`

## 2026-11-23 Hello Pix 1.3.16 桌面发布

- 发布提交：`469a3b4 fix(desktop): use standard Chrome user agent`
- 上线时间：`2026-11-23 23:00 CST` 左右
- 修复错误页重复导航、`ERR_ABORTED` 竞态和重试后无法重新显示。
- 新增 `ERR_CONNECTION_CLOSED (-100)` 中文提示。
- User-Agent 改为 Electron 45 实际 Chromium 版本的标准 Chrome UA。
- 生产记录：#190 Windows x64、#191 macOS x64、#192 macOS arm64。
- 1.3.15 的 #187/#188/#189 已停用并保留安装包用于回滚。
- 官网 `downloads.client_url` 与公告已切到 1.3.16。
- GitHub Release：
  `https://github.com/lingjie628-max/hellopix-translator/releases/tag/v1.3.16`
- 安装包 SHA256：
  - arm64 DMG：
    `72b65e7cebe9d8064cc5f527f748178180573c41b1053f0768c4c7fe3ce48031`
  - x64 DMG：
    `4cbb687b5032ef4eb4aaab4c9c52371c59892f4d68eeddc47e794ee08e9561d3`
  - Windows 安装版：
    `462393fd68b5b1ea968cafea2d7cb56b85664da05e73be8f7df3dd8d02051e4e`
- 验收：
  - 全量：`2781 pass / 0 fail / 85 known skips`。
  - 两架构 macOS 签名/entitlement 与两个 DMG 完整性通过。
  - 打包版连续运行 >60 秒。
  - 真机 WhatsApp 页面正常进入扫码登录，`unsupported=false`。
  - 三份生产更新清单客户端公钥验签通过。
- 发布前快照：
  `/root/hello-pix-release-1.3.16-20261123-220219`
- 详细回滚：
  `docs/1.3.16-发布与回滚.md`

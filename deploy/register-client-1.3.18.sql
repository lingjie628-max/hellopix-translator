-- 登记 Hello Pix 1.3.18 桌面发布记录。
-- 生产已于 2026-11-29 00:28 CST 应用；本文件用于留档和灾备重建。
-- 1.3.17 记录停用但保留，安装包继续用于回滚。

BEGIN;

UPDATE client_releases
SET enabled = false, updated_at = NOW()
WHERE version = '1.3.17'
  AND app = 'com.hellopix.desktop';

INSERT INTO client_releases
  (release_group, title, os, arch, app, version, url, enabled, note, sha256, min_version)
SELECT 'desktop', 'Hello Pix 1.3.18', 'Windows', 'x64', 'com.hellopix.desktop', '1.3.18',
       'https://pixfanyi.com/downloads/HelloPix-Setup-1.3.18.exe', true,
       '1.3.18：隐私与稳定性修复',
       '626cc0da3a64ad3616cf0bf6f2212e3219dbd774366f21082ca277293f9a4a2f', '1.2.0'
WHERE NOT EXISTS (
  SELECT 1 FROM client_releases
  WHERE version = '1.3.18' AND os = 'Windows' AND arch = 'x64'
    AND app = 'com.hellopix.desktop'
);

INSERT INTO client_releases
  (release_group, title, os, arch, app, version, url, enabled, note, sha256, min_version)
SELECT 'desktop', 'Hello Pix 1.3.18', 'macOS', 'x64', 'com.hellopix.desktop', '1.3.18',
       'https://pixfanyi.com/downloads/Hello%20Pix-1.3.18.dmg', true,
       '1.3.18：隐私与稳定性修复',
       '76ea05eecde460138771a6c0e1e47ceaed22ceddef145fa29fdf83ced405dbe6', '1.2.0'
WHERE NOT EXISTS (
  SELECT 1 FROM client_releases
  WHERE version = '1.3.18' AND os = 'macOS' AND arch = 'x64'
    AND app = 'com.hellopix.desktop'
);

INSERT INTO client_releases
  (release_group, title, os, arch, app, version, url, enabled, note, sha256, min_version)
SELECT 'desktop', 'Hello Pix 1.3.18', 'macOS', 'arm64', 'com.hellopix.desktop', '1.3.18',
       'https://pixfanyi.com/downloads/Hello%20Pix-1.3.18-arm64.dmg', true,
       '1.3.18：隐私与稳定性修复',
       '0bd19d6b83ba861b52e44035c54a0fb13d5444b805f64f217a9a5148710c9eee', '1.2.0'
WHERE NOT EXISTS (
  SELECT 1 FROM client_releases
  WHERE version = '1.3.18' AND os = 'macOS' AND arch = 'arm64'
    AND app = 'com.hellopix.desktop'
);

UPDATE client_releases
SET enabled = true, updated_at = NOW()
WHERE version = '1.3.18'
  AND app = 'com.hellopix.desktop';

UPDATE app_settings
SET value = '"https://pixfanyi.com/downloads/Hello%20Pix-1.3.18-arm64.dmg"'::jsonb,
    updated_at = NOW()
WHERE key = 'downloads.client_url';

UPDATE app_settings
SET value = '"1.3.18 已发布：修复聊天正文写入本地日志、畸形 Cookie 导致异常、生产密码校验阻塞，并加强桌面 IPC 来源校验。"'::jsonb,
    updated_at = NOW()
WHERE key = 'site.announcement';

DO $$
BEGIN
  IF (SELECT count(*) FROM client_releases
      WHERE version = '1.3.18' AND enabled = true
        AND app = 'com.hellopix.desktop') <> 3 THEN
    RAISE EXCEPTION '1.3.18 发布记录不是 3 条';
  END IF;
END $$;

COMMIT;

# 乐寓钥匙（LeYu Key）深圳阿里云 APP 备案与官方合规站点部署指南

本目录提供「乐寓钥匙（LeYu Key，`com.luchong.smartstaykey`）」用于中国大陆区 APP ICP 备案及 App Store 上架的官方静态合规站点与匿名公共元数据服务部署模板。

> **安全与隐私底线**：
> 1. 公开仓库中统一以 `leyu.example.com` 作为域名占位符，**切勿向 Git 仓库提交任何真实服务器公网/私网 IP、TLS 私钥或个人敏感凭据**；
> 2. 本服务仅托管纯静态页面（`index.html` / `privacy.html` / `support.html`）与公开合规元数据（`GET /api/v1/app-meta.json`），Nginx 默认配置 `access_log off;`，不接收、不记录任何住户通行凭证、房源标识或设备信息。

---

## 一、目录结构

```text
deploy/aliyun-beian/
├── README.md                     # 本部署与备案操作指引
├── nginx.conf.example            # HTTPS Nginx 静态服务配置模板（含安全头与免访问日志）
└── site/                         # 部署至服务器 /var/www/leyu-site 的静态站点根目录
    ├── index.html                # 官方合规主页（自动读取 app-meta.json 展示底部备案号栏）
    ├── privacy.html              # 中英文口径一致的新版隐私政策
    ├── support.html              # 技术支持页（兼容房源说明、有效凭证要求、失效处理与 FAQ）
    └── api/v1/app-meta.json      # 客户端匿名拉取的公共合规元数据 JSON
```

---

## 二、备案前准备与阿里云申报要点（深圳个人主体）

1. **核对阿里云深圳实例资格**：
   - 登录阿里云备案控制台，在「可备案实例」中确认华南 1（深圳）ECS 或轻量应用服务器满足中国内地地域、包年包月累计购买时长 ≥ 3 个月且具备公网带宽。
2. **购买本人实名域名**：
   - 以主办者本人身份证完成域名实名认证（广东省备案要求域名剩余有效期 > 30 天）。
   - 注意：**在管局正式批复备案号前，按工信部及属地管局规则请勿先行开放未备案域名的公网 Web 访问**（若新域名仅作 APP 备案或同步办理网站+APP 备案，请按阿里云初审专员指引控制解析/开站时机）。
3. **提交 APP ICP 备案信息**：
   - **App 名称**：`乐寓钥匙`（与 iOS 简中桌面名称 `CFBundleDisplayName` 及 App Store 简中名称保持完全一致）
   - **运行平台**：`iOS`
   - **Bundle ID**：`com.luchong.smartstaykey`
   - **公钥与 SHA-1 指纹**：从 Apple Developer 后台下载正式 **Apple Distribution** `.cer` 公开证书，在 macOS「钥匙串访问」中查看公共密钥与 SHA-1 指纹填写（仅需公开证书特征，切勿上传 `.p12` 私钥）
   - **接入域名与真实用途说明**：填写本人实名域名（如 `leyu.example.com`），说明客户端通过 `https://leyu.example.com/api/v1/app-meta.json` 获取应用公开合规备案元数据、隐私政策与技术支持服务；房门与表计业务由用户手机直连对应第三方房源平台。
4. **短信核验**：
   - 阿里云初审通过并提交管局后，收到工信部核验短信须在 **24 小时内**前往 `https://beian.miit.gov.cn/` 完成短信核验。

---

## 三、深圳阿里云 Linux 服务器部署步骤

以下均以占位域名 `leyu.example.com` 演示，实际操作时请替换为你的本人备案域名：

### 1. 上传静态站点文件

```bash
sudo mkdir -p /var/www/leyu-site
# 在本地开发机将 deploy/aliyun-beian/site/ 内容同步至服务器 /var/www/leyu-site/
sudo chown -R root:root /var/www/leyu-site
sudo chmod -R 755 /var/www/leyu-site
```

将 `/var/www/leyu-site/api/v1/app-meta.json` 中的 `privacyUrl` 与 `supportUrl` 替换为你的真实 HTTPS 域名：

```json
{
  "schemaVersion": 1,
  "appName": "乐寓钥匙",
  "englishName": "LeYu Key",
  "bundleId": "com.luchong.smartstaykey",
  "latestVersion": "1.0.2",
  "appIcpNumber": "粤ICP备2026XXXXXX号-1A",
  "siteIcpNumber": "粤ICP备2026XXXXXX号-1",
  "icpNumber": "粤ICP备2026XXXXXX号-1A",
  "icpUrl": "https://beian.miit.gov.cn/",
  "mpsBeianNumber": "",
  "mpsBeianUrl": "https://beian.mps.gov.cn/",
  "privacyUrl": "https://leyu.example.com/privacy.html",
  "supportUrl": "https://leyu.example.com/support.html",
  "announcement": "",
  "updatedAt": "2026-12-09"
}
```

> **重要区分（工信部备案展示规范）**：
> - `appIcpNumber`（及兼容字段 `icpNumber`）：填写 **移动应用 APP 备案号**（末尾带 `A`，如 `粤ICP备2026XXXXXX号-1A`），仅供 iOS 客户端读取并在设置页、法律页展示；
> - `siteIcpNumber`：填写 **网站备案号**（末尾无 `A`，如 `粤ICP备2026XXXXXX号-1`；若该域名仅做纯 APP 接口备案而未办网站备案则保持 `""`），供 `index.html` / `privacy.html` / `support.html` 页脚展示（亦可直接在 HTML 页脚 `<a id="icp-link" data-static-site-icp="...">` 静态写入）。

### 2. 配置 TLS 证书与 Nginx

1. 在阿里云数字证书管理服务申请该域名的免费 DV SSL 证书（Nginx 格式），下载 `fullchain.pem` 与 `privkey.pem` 放置于 `/etc/nginx/ssl/leyu.example.com/`（权限设为 `600`），或使用 `certbot` 签发 Let's Encrypt 证书。
2. 复制 `nginx.conf.example` 到 `/etc/nginx/conf.d/leyu.conf`，将 `leyu.example.com` 替换为你的真实域名。
3. 校验并重载 Nginx：

```bash
sudo nginx -t
sudo systemctl reload nginx
```

4. 使用中国大陆蜂窝网络验证接口与页面可达性：

```bash
curl -fsSL https://leyu.example.com/api/v1/app-meta.json
curl -I https://leyu.example.com/privacy.html
curl -I https://leyu.example.com/support.html
```

---

## 四、客户端打包注入与 App Store Connect 提审闭环

拿到管局批复的 APP 备案号后，通过环境变量一键构建并上传包含编译期备案号与官方站点接入能力的 Release 包：

```bash
APP_ICP_NUMBER="粤ICP备2026XXXXXX号-1A" \
OFFICIAL_SITE_BASE_URL="https://leyu.example.com" \
./scripts/upload_testflight.sh --cn
```

> 说明：`--cn`（或 `CN_RELEASE=1`）会启用中国大陆上架强制门禁校验，自动拦截未设置 `APP_ICP_NUMBER`、未以 `A` 结尾、残留 `XXXX` 占位符或仍使用 `example.com` 占位域名的误打包操作。

随后完成以下上架闭环：
1. **App Store Connect → 综合 → App 合规**：填入完整 APP ICP 备案号，并按实填写「人工智能生成或合成内容」与「安全评估」两项中国大陆声明。
2. **版本信息与供应范围**：将隐私政策 URL 与技术支持 URL 更新为 `https://leyu.example.com/privacy.html` 与 `https://leyu.example.com/support.html`，勾选「中国大陆」销售范围并随新版构建一并提交审核。
3. **公安联网备案（开通后 30 日内）**：登录全国互联网安全管理服务平台（`https://beian.mps.gov.cn/`），通过「APP 业务 → 新增 APP」（如含网站则同步提交网站业务）完成公安联网备案；获批后将编号写入 `app-meta.json` 的 `mpsBeianNumber` 字段即可自动在页脚展示。

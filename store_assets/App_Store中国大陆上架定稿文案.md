# 乐寓钥匙（LeYu Key）App Store 中国大陆上架定稿文案与合规填报手册

> **适用记录**：App Store Connect 现有记录 `6841346935` · Bundle ID `com.luchong.smartstaykey`
> **定稿基线**：`v1.0.2+4`（简中桌面名称 `CFBundleDisplayName`、商店简中名称与 APP ICP 备案申报名称三方严格统一为 **`乐寓钥匙`**）

---

## 一、简体中文（`zh-Hans`）商店全套定稿字段

| 字段 | 字符 / 字节上限 | 定稿内容 | 校验结果 |
| :--- | :--- | :--- | :--- |
| **名称（Name）** | ≤ 30 字符 | `乐寓钥匙` | 4 字符（与桌面显示名及备案名一致） |
| **副标题（Subtitle）** | ≤ 30 字符 | `蓝牙开房门、社区门禁与水电查询` | 15 字符 |
| **主分类 / 次分类** | 系统选项 | 主分类：`工具`；次分类：`生活` | 沿用现有分类 |
| **隐私政策网址** | HTTPS URL | `https://leyu.example.com/privacy.html` | 备案域名 HTTPS 就绪后切换 |
| **技术支持网址** | HTTPS URL | `https://leyu.example.com/support.html` | 备案域名 HTTPS 就绪后切换 |
| **营销网址（可选）** | HTTPS URL | `https://leyu.example.com/` | 官方合规主页（含底部备案栏） |

> 注：以上 `leyu.example.com` 为本人实名备案域名占位符，实际提审时替换为已获批 ICP 备案并完成 HTTPS 部署的真实域名。

### 1. 推广文本（Promotional Text，≤ 170 字符）

```text
回家时，用 iPhone 打开已授权的房门和社区门禁。主动启动归家待命后，可从锁屏或灵动岛查看剩余时间。房源已接入智能表计时，还能查看最近一次抄表读数与每日用量。首次打开可先体验示例房源。
```
*（共 94 字符）*

### 2. 关键词（Keywords，≤ 100 UTF-8 字节，无任何第三方商标及 Apple 商标）

```text
近场门锁,单元门,快捷指令,操作按钮,实时活动,水电表,用电记录,用水记录
```
*（30 个汉字 × 3 + 7 个英文逗号 × 1 = **97 UTF-8 字节** ≤ 100 字节，不含任何第三方公寓品牌、门锁厂商商标、Bluetooth SIG 文字商标或 Apple 设备商标）*

### 3. 应用描述（Description，≤ 4,000 字符）

```text
乐寓钥匙是面向兼容公寓在租住户的独立辅助工具。当前版本需要住户自行提供本人有效的通行凭证；导入后，iPhone 会直接向对应房源服务平台核验权限，用于操作本人有权使用的房门和社区公区门禁，并查询已接入房源的水电抄表读数。首次打开应用且尚未绑定房源时，可先点击「体验示例房源」浏览完整界面。

【房门与社区门禁】
走到已授权的房门旁，轻点开锁即可建立蓝牙连接，实时查看连接进度、门锁电量参考和开门结果。进入「公区」页面可查看本人名下有权使用的单元门与出入口，了解每处门禁支持的远程或蓝牙开门方式，并可指定一处常用出入口作为默认联动门禁。

【主动归家待命】
由住户主动启动限时归家待命后，手机会在设定时段（1 至 30 分钟可调）内感应已绑定的房门锁，走近至设定信号范围时尝试开锁；解锁完成或倒计时结束后自动停止扫描并恢复休眠。待命期间可从锁屏实时活动或支持机型的灵动岛查看剩余时间，也可随时点击「结束待命」提前停止。支持操作按钮或快捷指令的机型可将「归家通行」绑定至快捷入口，实际体验取决于系统蓝牙与通知授权状态。

【水电读数与每日用量】
查看已接入房源最近一次网关抄表读数及按日统计的用电、用水记录。具体可查看的表计类型和历史明细取决于所在房源的实际接入情况。

【本机数据管理与隐私说明】
您主动导入的通行凭证、房源标识及蓝牙外设配对信息保存在本机应用沙盒内，开发者不收集、不存储或中转个人通行凭证；执行开锁、开启门禁或刷新水电表时，手机会直接向对应第三方房源服务平台发起请求以核验权限。应用内置「隐藏地点」显示开关，并支持在设置页随时执行「清除全部本地数据」清空本机保存的凭证、缓存、偏好设置与诊断日志（不影响房源运营方管理的租约权限）。

本应用由独立开发者提供，与任何公寓运营方或门锁制造商无隶属或官方合作关系。兼容房源说明、凭证失效处理及常见问题请查阅技术支持页面。
```

### 4. 此版本的新增内容（What's New in This Version）

```text
• 合规信息更新：在「设置与通行凭证」及《隐私政策》《用户协议》页面增加 ICP 备案信息展示与工信部查询入口，补充技术支持与常见问题快捷入口。
• 隐私说明完善：对齐中英文隐私政策口径，清晰说明本机沙盒存储机制、向第三方房源服务平台的直连核验方式及「清除全部本地数据」的作用范围。
• 体验细节优化：优化归家待命实时活动紧凑倒计时显示与地点隐私保护细节。
```

---

## 二、英文（`en-US`）商店全套对齐字段

| Field | Limit | Approved Copy | Check |
| :--- | :--- | :--- | :--- |
| **Name** | ≤ 30 chars | `LeYu Key` | 8 chars |
| **Subtitle** | ≤ 30 chars | `Smart Lock, Gate & Meter Tool` | 29 chars |
| **Privacy Policy URL** | HTTPS URL | `https://leyu.example.com/privacy.html` | Bilingual ZH/EN |
| **Support URL** | HTTPS URL | `https://leyu.example.com/support.html` | Support & FAQ |

### 1. Promotional Text (≤ 170 chars)

```text
Open authorized apartment doors and community gates on iPhone. Start Return-Home standby with a Lock Screen countdown, check utility meter readings, or try Demo Mode.
```
*(166 characters)*

### 2. Keywords (≤ 100 UTF-8 bytes, zero third-party trademarks)

```text
smart lock,apartment,proximity key,community gate,utility meter,electricity,water usage,shortcuts
```
*(97 UTF-8 bytes ≤ 100 bytes, zero third-party / Bluetooth SIG / Apple wordmarks)*

### 3. Description (≤ 4,000 chars)

```text
LeYu Key is an independent utility designed for residents of compatible apartments. The current version requires residents to provide their own valid access credential. Once imported, your iPhone communicates directly with the corresponding property service platform to verify permissions, allowing you to operate authorized room locks and community gates and view connected utility meter readings. Before binding a residence, you can explore the interface offline using the built-in Demo Property mode.

Room Locks & Community Gates
Stand near your authorized room door and tap Unlock to connect over Bluetooth and view live connection progress, battery reference, and unlock results. In the Gates tab, browse authorized building entrances, check whether each gate supports remote or Bluetooth access, and select a default gate for Return-Home linkage.

User-Initiated Return-Home Standby
When you explicitly start a time-bounded Return-Home standby window (adjustable from 1 to 30 minutes), the app senses your paired room lock during that window and attempts to unlock as you approach, returning to idle sleep once unlocked or when the timer expires. View remaining time from Lock Screen Live Activities or Dynamic Island on supported models, or stop standby at any time. You can also assign the Return-Home shortcut in the Shortcuts app or Action Button settings after granting Bluetooth permission.

Utility Readings & Daily Usage
Check the most recent gateway meter reading and daily electricity or water usage history for connected units. Available meters and records depend on your residence's hardware setup.

On-Device Sandbox & Privacy Controls
Imported credentials, unit identifiers, and Bluetooth peripheral UUIDs are stored inside your iPhone's local app sandbox; the developer does not collect, store, or relay personal credentials. When unlocking doors, opening gates, or refreshing meters, your iPhone sends requests directly to the corresponding property service platform to verify permissions. Toggle Hide Location to mask room and gate names on screen, or use Clear All Local Data in Settings at any time to erase local credentials, caches, preferences, and diagnostic logs on this device without affecting lease permissions managed by your property operator.

LeYu Key is provided by an independent developer and is not affiliated with or endorsed by any apartment operator or lock manufacturer. Visit the Support page for compatibility notes, expired-credential troubleshooting, and FAQs.
```

### 4. What's New in This Version (English)

```text
• Compliance & Support Updates: Added ICP filing display with direct MIIT verification links in Settings and Legal pages, plus quick access to Support & FAQs.
• Aligned Bilingual Privacy Policy: Clarified local sandbox storage, direct permission verification requests to third-party property platforms, and the exact scope of Clear All Local Data.
• UI Refinements: Improved Live Activity compact countdown presentation and location privacy masking.
```

---

## 三、App Store Connect「App 合规」中国大陆专项填报指南

Apple 已将中国大陆备案与合规模块集中至 **「App Store Connect → 我的 App → 乐寓钥匙 → 综合 → App 合规（App Compliance）」**：

1. **App ICP 备案号（ICP Filing Number）**
   - 填入广东省通信管理局正式批复的完整移动应用备案编号（例如：`粤ICP备2026XXXXXX号-1A`，**务必保留末尾的服务序号与字母 `A`**）。
   - 核验规则：Apple 后台会按已配置的简体中文应用名称（`乐寓钥匙`）及主办者信息比对工信部公示库；若提示校验未通过，先前往 `https://beian.miit.gov.cn/` 切到 **APP** 标签核对公示全称与编号。
2. **大陆合规声明一：人工智能生成或合成内容（AI-Generated or Synthetic Content）**
   - **填报建议**：由账户持有人（Account Holder）或管理员逐项核对问题后选择 **「否（No）」**。
   - **事实依据**：本应用仅提供蓝牙门锁/门禁通信控制与水电表抄表读数查询，不包含任何大语言模型、AIGC 文本/图像/音视频生成或深度合成内容传播功能。
3. **大陆合规声明二：安全评估（Security Assessment）**
   - **填报建议**：由账户持有人或管理员逐项核对问项后选择 **「否（No）」**。
   - **事实依据**：本应用无用户账号注册体系、无评论社区/论坛/直播等具有舆论属性或社会动员能力的信息服务，亦无端到端加密即时通信聊天功能（蓝牙门锁的近场指令通信不属于互联网即时聊天或社交通信服务）。
4. **App 隐私问卷（App Privacy Details）复核说明**
   - 开发者本人无业务后台数据库、无广告或统计 SDK，官方合规站点（`/api/v1/app-meta.json`）为纯匿名 `GET` 且 Nginx 关闭访问日志落盘，开发者侧符合 Apple 对开发者「未收集数据（Data Not Collected）」的定义；在隐私政策与产品描述中已如实披露手机向用户所绑定的第三方房源平台直连核验权限的机制。
5. **开通中国大陆供应与公安联网备案**
   - 在「价格与销售范围 → App 供应情况」保留原有国家/地区勾选，新增勾选 **「中国大陆」**，随包含编译期备案号的新构建一并提交审核。
   - 上线开通之日起 **30 日内**，登录全国互联网安全管理服务平台（`https://beian.mps.gov.cn/`），进入「APP 业务 → 新增 APP」独立办理公安联网备案。

---

## 四、App Review 审核备注模板（Review Notes）与实拍附件清单

### 1. 提审前必查附件
- **硬件配对与开锁实拍视频（强烈建议随附）**：使用另一台手机/相机实拍运行待审构建的 iPhone 在获准测试的实体门锁旁完成蓝牙连接与开锁的完整连贯过程（拍摄画面注意遮挡真实楼栋门牌及门锁 MAC 标签，切勿仅提交纯屏幕录制）。
- **新安装未绑定态备案号自检**：确认审核员在首次安装、尚未导入任何凭证的状态下，点击同意弹窗中的《隐私政策》/《用户协议》，或点击首页右上角齿轮进入「设置与通行凭证」，均可直接看到完整 ICP 备案号并点击跳转 `https://beian.miit.gov.cn/`。

### 2. 审核备注模板（中英双语，提审前替换方括号占位内容）

```text
【中文审核说明】
1. 离线示例体验路径（无需账号凭证）：首次打开应用阅读并同意隐私提示后，在首页点击「体验示例房源」（或在右上角「设置与通行凭证」点击「暂未入住？加载示例房源预览完整功能」）。该演示模式使用虚构房源、门禁及表计数据，可完整浏览房门开锁反馈、归家待命倒计时、公区门禁列表及水电每日用量图表，不会控制任何真实门锁。
2. 正式硬件交互与实拍演示：正式功能面向兼容公寓在租住户，需导入住户本人在有效租期内的通行凭证，随后由手机直连对应房源平台核验权限并通过蓝牙操作门锁。附件视频［填写实拍视频文件名或可访问 HTTPS 链接］实拍展示了本构建版本在获准测试的实体门锁旁完成蓝牙连接与开锁的真实过程。
3. 中国大陆 ICP 备案信息查验路径：即使在未绑定任何房源的初始状态下，点击首页右上角齿轮进入「设置与通行凭证 → 帮助与隐私 → ICP 备案号」（以及设置页底部页脚、或《隐私政策》《用户协议》页面底部），均可显著查看完整备案号［粤ICP备2026XXXXXX号-1A］，点击即可通过系统浏览器跳转工信部备案管理系统（https://beian.miit.gov.cn/）核验。

[App Review Notes - English]
1. Offline Demo Mode (No Credentials Required): After accepting the initial privacy notice, tap "体验示例房源" (Try Demo Property) on the Home screen (or load it from Settings at the top-right gear icon). Demo Mode uses fictional residence, gate, and utility meter data so you can inspect the full UI—including door unlock feedback, Return-Home standby timer, community gates, and daily utility usage charts—without operating physical hardware.
2. Physical Smart Lock Video Demonstration: Live unlocking requires physical proximity to a compatible Bluetooth smart lock and a valid resident credential. Please refer to the attached hardware demonstration video [insert video filename or accessible HTTPS URL], filmed externally with a second camera, showing this build connecting to and unlocking an authorized physical smart lock over Bluetooth.
3. China Mainland ICP Filing Verification: Even on a fresh install without any bound residence, open Settings (top-right gear icon) -> Help & Privacy -> ICP Filing Number (also shown in the Settings footer and at the bottom of the Privacy Policy / Terms pages) to view the full ICP number [粤ICP备2026XXXXXX号-1A] and tap it to open the official MIIT registry (https://beian.miit.gov.cn/) in Safari.
```

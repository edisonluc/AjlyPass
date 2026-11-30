<p align="center">
  <img src="./screenshots/app_icon.png" width="108" height="108" alt="智寓钥匙 AjlyPass App Icon" style="border-radius: 24px;" />
</p>

<h1 align="center">智寓钥匙 · AjlyPass</h1>

<p align="center">
  <strong>面向「安居乐寓」住户打造的第三方开源智能门锁、社区门禁与水电表管理助手</strong><br />
  基于 <strong>Flutter + iOS 原生协同（<code>CoreBluetooth</code> / <code>AppIntents</code> / <code>ActivityKit</code>）</strong> 构建
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-iOS%2016.2%2B-0A84FF?style=flat-square" alt="iOS 16.2+" />
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dynamic%20Island-ActivityKit-30D158?style=flat-square" alt="Dynamic Island" />
  <img src="https://img.shields.io/badge/License-严禁商用%20(Non--Commercial)-FF453A?style=flat-square" alt="Non-Commercial License" />
</p>

> [!IMPORTANT]
> **⚠️ 开源协议与严禁商用声明（Non-Commercial Only）**
> 1. **严禁任何商业用途**：本项目仅供个人技术学习交流及 **安居乐寓合法在租住户本人免费自用**。**严禁任何形式的商业化行为**（包括但不限于在闲鱼/淘宝等平台付费代签名代安装、售卖 IPA 安装包或激活码、植入广告推广或用于商业衍生产品），违者保留追究法律责任的权利，完整条款见 [LICENSE](./LICENSE)。
> 2. **非官方独立项目**：本项目为住户个人开发的第三方开源辅助工具，与「安居乐寓」官方及门锁制造商无任何隶属、合作或官方授权关系；仅限对本人名下合法在租授权房源使用。

---

## 项目简介

住过 **安居乐寓** 的朋友都有体会：每天下班拎着东西回家，站在楼下单元门前和房间门前都要掏出手机解锁、打开微信、等待小程序加载、再点开门蓝牙连接，流程繁琐且走廊弱网时经常卡顿。

**AjlyPass（智寓钥匙）** 将「安居乐寓」住户日常高频使用的 **房门蓝牙锁、社区单元门禁、智能水电表读数账单** 浓缩进一个毫秒级启动的原生体验客户端，并深度融合 iPhone **操作按钮（Action Button）** 与 **灵动岛实时倒计时（Live Activity）**：

- 走到楼下轻按一下 iPhone 侧边操作按钮，**无弹窗静默秒开社区门禁**，同时 **灵动岛自动亮起归家倒计时**；
- 手机揣回兜里直接回家，走近房门自动完成近场蓝牙预握手，**跨入设定距离即刻秒开房门锁**；
- 进屋关门瞬间，灵动岛自动收起，后台恢复 **100% 零蓝牙扫描、零定位、零耗电休眠**，绝不在屋内误开锁或消耗门锁干电池。

---

## 界面与功能预览

| 房门蓝牙秒开 | 归家联动与灵动岛读秒 | 社区门禁工作台 | 智能水电表看板 | 双色主题与本地隐私 |
| :---: | :---: | :---: | :---: | :---: |
| <img src="./screenshots/01_hero_unlock.png" width="180" alt="房门蓝牙直连秒开" /> | <img src="./screenshots/02_return_home_pipeline.png" width="180" alt="一键归家联动与灵动岛实时读秒" /> | <img src="./screenshots/03_community_gates.png" width="180" alt="社区单元门禁一屏掌控" /> | <img src="./screenshots/04_utility_meters.png" width="180" alt="水电读数与账单一目了然" /> | <img src="./screenshots/05_light_theme_privacy.png" width="180" alt="双色极简外观与本机隐私保护" /> |

---

## 核心特性

1. **安居乐寓房门锁蓝牙极速秒开**
   - 并行发起云端一次性加密开门指令获取与本地 `CoreBluetooth` 直连，首次开门后自动缓存门锁外设 `UUID`，后续门前直连秒开。
   - 精密环形进度指示与触觉震动反馈，连接、发包与门锁硬件 `EE08` 确认状态一目了然。

2. **iOS「归家无感通行」双档近场引擎**
   - **三态有界状态机（`idle` ➔ `returningHome` ➔ `unlockingRoom`）**：日常处于 100% 零蓝牙扫描、零定位、零定时器休眠态，彻底杜绝屋内误连开锁与后台耗电。
   - **社区门禁「云端优先 + 蓝牙兜底」**：触发联动时优先走 `3.0s` HTTP 远程开门，遇到地库或弱网超时自动无缝切换本地蓝牙 `miniKey`（`AC01C8`）直连开门。
   - **58 秒滚动指令保鲜 + `5Hz` 近场预握手热备**：待命窗口内每 58 秒后台刷新内存中一次性开锁包；远距（`< -78 dBm`）脉冲快测快放不占门锁单通道，走近房门约 `4.5m` 内（`≥ -78 dBm`）自动提前完成特征订阅与 `0.2s`（5Hz）高频测距，达到门前阈值（默认 `-66 dBm`，可自由滑块调节）零网络等待直接写包秒开。
   - **硬件级跨电梯唤醒**：基于 iOS 原生 `UIBackgroundModes: bluetooth-central` 挂起外设连接机制，乘梯途中无需索要任何系统定位权限。

3. **灵动岛与锁屏实时倒计时（`ActivityKit`）**
   - 启动归家联动后自动在 **灵动岛（紧凑态 / 最小态 / 长按展开态）** 与 **锁屏横幅** 显示倒计时，由 iOS 系统原生计时器（`timerInterval`）驱动渲染，0 后台轮询耗电。
   - 远距感应为冰蓝图标，进入门前 4.5m 近场热备自动切换翠绿就绪态，房门解锁后显示绿色确认 `2.2s` 自动消失。
   - 支持长按灵动岛或在锁屏直接点击 **`■ 结束待命`**（`StopHomeReturnIntent`）一键停止并休眠；锁屏与灵动岛自动隐去具体楼栋与门牌号，防止旁人窥屏暴露住址。

4. **无弹窗静默快捷指令（完美适配 Action Button）**
   - 原生提供两条 `AppIntent` 快捷指令，已移除多余顶部横幅弹窗，触发干脆安静：
     - **`归家无感通行`**（短标题：`归家通行`，图标：`key.radiowaves.forward.fill`）：推荐绑定 iPhone 15 Pro 及以上机型的侧边 **操作按钮（Action Button）**，盲按一下静默开社区大门并唤起灵动岛归家倒计时。
     - **`解锁房门`**（短标题：`解锁房门`，图标：`lock.open.fill`）：站在房门旁无需亮屏直接后台蓝牙解锁房门。

5. **安居乐寓公区门禁与智能水电表看板**
   - **公区页**：自动同步在租门店名下授权的单元大门、园区出入口及车库门禁，支持「全部门禁 / 远程支持 / 仅蓝牙」筛选、远程与蓝牙双模开门、指定默认联动门禁。
   - **水电页**：实时拉取房间智能电表、智能水表最新抄表读数、计费单价、待结算用量及本期电水费占比。

6. **单 Token 全自动发现房源 + 离线演示模式**
   - 无需手动查找填写租约 ID、门店 ID 或门锁 MAC：仅需提供本人在租账号的单一 `applet-token`（支持直接从剪贴板智能提取原始请求头/`cURL` 文本，或通过 `smartkey://import?token=...` / `ajlypass://import?token=...` 链接唤起），自动完成在租合约、房间号、门锁 MAC 与公区门禁全套配置，支持多房源切换。
   - 内置离线演示模式：点击「体验示例房源」或输入测试码 `DEMO-2026` 即可免凭证体验全部界面与灵动岛倒计时。
   - 内置 **纯黑 OLED / 极简浅色 / 跟随系统** 三种外观模式。

---

## 快速上手指南

### 1. 环境准备与本地编译
- **开发环境**：macOS + Xcode `16.0+`（iOS `16.2+` SDK） + Flutter `3.x`（iOS 插件采用 Swift Package Manager 自动管理，无需安装 CocoaPods）。
- **克隆与运行**：
  ```bash
  git clone https://github.com/edisonluc/AjlyPass.git
  cd AjlyPass
  flutter pub get
  flutter run
  ```
- **真机签名安装**：
  1. 使用 Xcode 打开 `ios/Runner.xcodeproj`；
  2. 在左侧选中 `Runner` Target，进入 `Signing & Capabilities`：
     - 勾选 `Automatically manage signing`，选择你的 Apple ID 个人团队或开发者团队；
     - 若提示 Bundle ID 已被占用，将 `Runner` 的 `Bundle Identifier` 改为你自己的唯一前缀（如 `com.yourname.ajlypass`），并将 `LockLiveActivityExtension` 的 `Bundle Identifier` 同步改为同一前缀加 `.LiveActivity`（如 `com.yourname.ajlypass.LiveActivity`）即可（实时活动通过系统 `ActivityKit` 通信，**无需配置 App Groups**）；
  3. 连接 iPhone 真机点击 Run 即可编译安装（亦可使用 `./scripts/build_ipa.sh` 导出未签名 IPA 后通过自签工具安装，注意免费个人证书若不支持扩展可仅签主包体验除灵动岛外的全部功能，付费开发者证书支持完整灵动岛扩展）。

### 2. 安居乐寓房源绑定与操作按钮配置
1. **绑定凭证**：获取你本人在租安居乐寓小程序请求中的 `applet-token`（复制单独的 Token 字符串、请求头或整段 `cURL` 均可），打开 App 右上角 **「设置与通行凭证」 ➔ 「从剪贴板粘贴并自动绑定」**，应用将自动拉取房号与门锁硬件信息。
2. **首次蓝牙配对**：站在自家房门旁，点击首页右侧环形 **「开锁」** 按钮成功开门一次，即可完成本机蓝牙外设 `UUID` 极速直连缓存。
3. **绑定 iPhone 操作按钮**：前往系统 **设置 ➔ 操作按钮 ➔ 快捷指令**，搜索并选择 **「智寓钥匙 ➔ 归家通行」**。此后每次归家走到社区门禁前，揣兜轻按侧边键即可享受无感归家通行。

---

## 工程目录结构

```text
AjlyPass/
├── lib/
│   ├── main.dart                                # 应用入口与全局初始化
│   ├── app.dart                                 # 主题监听、URL Scheme 路由与主页挂载
│   ├── core/                                    # NeoServer 调色板主题 (NsPalette)、常量、工具与诊断日志
│   ├── pages/                                   # 门锁首页、公区门禁、智能水电、设置凭证、隐私声明与日志页
│   ├── services/                                # 安居乐寓接口客户端、BLE 门锁通信、档案存储与 MethodChannel 桥接
│   └── widgets/                                 # 通用卡片控件与「归家联动」三节点拓扑参数组件
├── ios/
│   ├── Runner/
│   │   ├── AutoUnlockManager.swift              # 原生三态归家引擎、双档 BLE 测距预握手与 ActivityKit 调度
│   │   ├── UnlockIntent.swift                   # 无弹窗静默快捷指令（归家无感通行 / 解锁房门）
│   │   ├── HomeReturnActivityAttributes.swift   # 主包与扩展共享的实时活动属性及「结束待命」交互指令
│   │   ├── PrivacyInfo.xcprivacy                # 主应用隐私清单
│   │   └── Info.plist                           # 蓝牙权限说明、URL Schemes 与实时活动配置
│   └── LockLiveActivity/
│       ├── LockLiveActivityWidget.swift         # 灵动岛（Compact / Minimal / Expanded）与锁屏实时倒计时视图
│       ├── PrivacyInfo.xcprivacy                # 扩展组件隐私清单
│       └── Info.plist                           # WidgetKit 扩展入口配置
├── screenshots/                                 # 应用图标与功能预览截图
├── scripts/                                     # IPA 归档与真机安装辅助脚本
├── test/                                        # 凭证解析与工具函数单元测试
└── LICENSE                                      # 个人非商业开源许可协议（严禁商用）
```

---

## 隐私与安全承诺

- **100% 纯本机直连架构**：所有通行凭证（`applet-token`）、租约房间标识与蓝牙外设 `UUID` 仅保存在你手机本地系统沙盒（`SharedPreferences` / `UserDefaults`）中，仅在操作时由手机直接请求安居乐寓接口；**本项目不设任何作者服务器、无任何统计或追踪 SDK**，可随时在源码中审计每一行网络请求，亦可在设置页一键「清除全部本地数据」。

---

## 开源协议（License）

本项目采用 **[个人非商业开源许可协议（Personal Non-Commercial License）](./LICENSE)** 发布：
- ✅ 允许个人学习、代码研究、自编译及安居乐寓住户本人免费自用；
- ❌ **严禁任何商业用途、付费售卖、有偿代签代装、广告变现或商业产品集成**。

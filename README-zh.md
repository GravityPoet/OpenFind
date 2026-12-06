<h2 align="center">🌐 <a href="./README.md">English Version — Read in English</a></h2>

<div align="center">

<img src="Scripts/Assets/OpenFindIcon.png" width="88" alt="OpenFind 应用图标" />

<h1>OpenFind</h1>

<p><strong>1 个轻量、私密的 Mac 应用，替代 5 款日常工具——秒找文件以及截图、PDF、压缩包里的文字，加密保存剪贴板历史，合上电脑盖也能保持运行，按需唤醒外接硬盘，还能一键锁键盘安心擦拭。</strong></p>

<p>
  <a href="https://github.com/GravityPoet/OpenFind/releases/latest"><img src="https://img.shields.io/github/v/release/GravityPoet/OpenFind?display_name=tag&style=flat-square&color=0071e3" alt="最新发布版本" /></a>
  <a href="#60-秒极简上手"><img src="https://img.shields.io/badge/macOS-14%2B%20Apple%20Silicon-111111?style=flat-square&logo=apple&logoColor=white" alt="支持 macOS 14+ Apple 芯片" /></a>
  <a href="#许可与商业授权"><img src="https://img.shields.io/badge/License-AGPL--3.0%20%2F%20Commercial-blue?style=flat-square" alt="AGPL-3.0 开源与商业双许可" /></a>
</p>

<p>
  <a href="https://github.com/GravityPoet/OpenFind/releases/latest/download/OpenFind.dmg"><strong>立即下载 macOS DMG 安装包（&lt; 10 MB，Apple 芯片）</strong></a>
  &nbsp;·&nbsp;
  <a href="#许可与商业授权">商业授权咨询</a>
</p>

</div>

![OpenFind 首次引导：五项原生 macOS 能力与快捷键，底部已索引 278 万+ 文件](docs/assets/openfind-welcome.png)

| 紧凑搜索窗口 | 统一界面与引擎设置 |
| :---: | :---: |
| ![OpenFind 紧凑搜索窗口，278 万+ 文件索引就绪](docs/assets/openfind-search.png) | ![OpenFind 搜索、防休眠、触发器、外接磁盘、剪贴板历史与键盘清洁统一设置面板](docs/assets/openfind-interface-size.png) |

<p align="center">想先看 1 分钟上手实录？<a href="docs/assets/OpenFind-60s-demo.mp4">观看 60 秒演示视频（MP4）</a> 或查看 <a href="https://github.com/GravityPoet/OpenFind/releases/latest">最新发布说明</a>。</p>

---

## 为什么做 OpenFind？

为了把 macOS 调教顺手，大多数开发者和重度用户最后都在菜单栏里挂了 **5 个独立的后台应用**：搜索启动器、剪贴板历史、防休眠工具、移动硬盘防掉盘脚本、清洁键盘锁。结果是 5 个进程各自常驻吃内存、快捷键互相打架、多个订阅费叠加，还把复制过的密码和 API Key 明文留在硬盘或云端。

**OpenFind 用一个不到 10 MB 的原生 Swift 6 / SwiftUI 应用统一解决这五类高频刚需——无 Electron、无云端依赖、无任何遥测。**

实测胜过口号——开启实时文件索引并连续运行 **21 小时**后，活动监视器中单进程内存占用仅 **274.3 MB**：

![活动监视器实测：OpenFind 单进程连续运行 21 小时后内存占用 274.3 MB](docs/assets/openfind-memory-actual.png)

| 对比维度 | OpenFind（1 个原生 Swift 应用） | 5 款独立软件组合（Spotlight + 剪贴板 + 防休眠 + 脚本） | 付费订阅套件 / 云端启动器 |
| :--- | :--- | :--- | :--- |
| **资源占用与体量** | **单个原生进程**（< 10 MB DMG；`mmap` 二进制索引，连续运行 21 小时实测约 274 MB） | 5 个常驻进程各占内存、电量与菜单栏空间 | 笨重的 Electron 或云同步后台，叠加多项订阅费 |
| **深层文件与正文搜索** | **毫秒级 `mmap` 路径索引** + 穿透代码、PDF、Office、iWork、`.zip`/`.tar.gz` 压缩包与**本机 Vision OCR**（图片/扫描 PDF） | 扫描慢，普遍无法免解压查 ZIP 或识别扫描件文字 | 往往需要另购独立搜索工具，或依赖云端索引 |
| **剪贴板隐私与安全** | **AES-GCM 加密 SQLite**（`secure_delete=ON`），本机截图 OCR、顺序粘贴栈、自动排除 1Password/钥匙串 | 明文存储或未加密缓存，极易泄露密码与密钥 | 云端同步剪贴板导致敏感内容离开本机 |
| **防休眠与硬件助手** | **合盖运行（Clamshell）**、14 种自动化触发器、Amphetamine 兼容 AppleScript、外接磁盘助手与键盘锁 | 需额外安装 3 款小工具或维护脆弱脚本 | 通常不包含 |
| **隐私与许可模式** | **100% 本地优先**，`AGPL-3.0-only` 开源免费，支持**商业双许可** | 闭源工具混杂、更新零散、隐私口径不一 | 持续按月收费且无法审计源码 |

**什么时候不该选 OpenFind：**
- **你需要支持 Intel（`x86_64`）Mac、macOS 13 及更早版本、Windows 或 Linux** —— OpenFind 仅面向 macOS 14+ 的 Apple 芯片（`arm64`）Mac。
- **你需要云端 AI 语义搜索、跨设备云剪贴板同步或海量第三方插件市场** —— OpenFind 坚持本地优先与开箱即用，不做云端账号体系。
- **你需要零提示的 Apple 公证商业分发包** —— 公开客户包使用 OpenFind 固定自签名证书，首次启动需在“隐私与安全性”点击一次“仍要打开”（团队可自行用 Developer ID 签名公证，或联系商业授权）。

---

## 三个决定下载的核心能力

### 1. 秒找文件和正文——连截图、扫描 PDF 和 ZIP 压缩包里的字也能直接搜
- **数百万文件无感检索**：二进制 `mmap` 索引直接映射数百万路径，不撑爆堆内存；配合 `FSEvents` 实时同步，`git pull` 或终端新建文件立刻可查。
- **免解压穿透文档与本机文字识别**：支持搜索代码、PDF、Word/Excel/PowerPoint、Apple iWork，并在不落盘解压的情况下流式检索 `.zip` / `.tar.gz` 压缩包内容。调用 macOS 原生 Vision 框架按需识别 PNG、JPEG、HEIC、WebP、TIFF、BMP 图片及无文字层扫描 PDF 中的中英文正文——无需下载 AI 模型、不上传云端。*（仅匹配识别出的文字，不包含画面描述、语义检索或音视频内容搜索。）*
- **极速启动器 + 标签页文件浏览器（`⇧⌘B`）**：快速搜索（`⌃⌥F` 或可选双击 `⌃`）一站直达应用、文件、系统设置、Safari/Chrome 书签与阅读列表、已授权联系人、科学/进制计算，以及直连 **终端.app、Ghostty 1.3+、iTerm2 3+** 执行命令，支持中英文与拼音。命中结果可一键转入内置 Finder 风格文件浏览器（图标/列表/分栏/画廊视图、Quick Look、批量重命名、ZIP 压缩解压、撤销/重做）。

### 2. 加密剪贴板历史：密码更安全，截图复制就能搜文字
- **专为常复制密钥的开发者设计**：每条记录均通过 AES-GCM 加密写入加固 SQLite 数据库（开启 `PRAGMA secure_delete=ON` 与 `PRAGMA trusted_schema=OFF`，文件权限 `0600`），剪贴板正文绝不进入日志，自动跳过 1Password、钥匙串等敏感来源。
- **截图复制即变可搜索文本**：复制任意截图或图片，Vision 框架在本地自动提取文字，日后凭关键词即可找回报错截图或文档片段。
- **高效回贴且配置可迁移**：呼出即双栏实时预览，内置**顺序粘贴栈（Paste Stack）**与常用**文本片段（Snippets）**；可在“设置 → 搜索 → 配置与同步”导出或通过私人文件夹同步偏好与片段，而剪贴板历史、加密密钥、系统权限与本机磁盘目标严格保留在各自 Mac 上。

### 3. 合盖不休眠、按需唤醒外接硬盘、一键锁键盘
- **智能防休眠与合盖不中断**：支持定时、无限期、指定 App 运行期间或文件下载期间保持唤醒，内置 **14 种自动化触发条件**（时间表、空闲时长、Wi-Fi、DNS、IP、Cisco AnyConnect VPN、挂载卷、应用、CPU 占用、显示器、蓝牙、音频输出、USB、电池/电源），支持低电量自动恢复休眠与 **Amphetamine 兼容 AppleScript** *（与 Amphetamine 无关联）*。合盖模式通过 `pmset disablesleep` 生效并需管理员授权（支持可选的一次性受限系统规则，绝不保存密码）。
- **外接磁盘助手**：按文件夹直观展示连接与可写状态，提供单次轻量唤醒，默认绝不启动后台轮询循环。*（可选的高级持续模式仅在手动开启后定时写入有上限的小标记文件，会增加耗电，且不能修复线缆、供电、扩展坞、驱动或固件导致的断连。）*
- **一键键盘锁（`⌥⌘K`）**：快捷键瞬间拦截键盘输入，安心擦拭键帽或防止宠物误触；自动识别 macOS 安全输入状态，不会在系统拦截按键事件时误报“锁定成功”。

---

## 60 秒极简上手

> **前置要求**：macOS 14.0+（Sonoma 或更高版本）· Apple 芯片（`arm64`）Mac · 仅从源码编译或运行 CLI 时需要 Xcode 16+ / Swift 6.0

### 方式一：安装已签名的 macOS 客户端（推荐）

**通过 Homebrew 一键安装（Apple 芯片）：**

```bash
brew install --cask GravityPoet/tap/openfind
```

**或手动下载 DMG 安装：**

1. 直接下载最新正式版 **[`OpenFind.dmg`](https://github.com/GravityPoet/OpenFind/releases/latest/download/OpenFind.dmg)**（如需校验完整性，可在 [最新发布页](https://github.com/GravityPoet/OpenFind/releases/latest) 同步下载 `OpenFind.dmg.sha256`）。
2. 将安装包与校验文件放在同一目录并核对哈希：

```bash
shasum -a 256 -c OpenFind.dmg.sha256
```

预期输出：

```text
OpenFind.dmg: OK
```

3. 双击打开 `OpenFind.dmg`，将 `OpenFind.app` 拖入 **“应用程序”** 并从 **Finder → 应用程序** 启动。按 `⌃⌥F` 呼出快速搜索，按 `⌃⌥C` 打开加密剪贴板。

> **首次启动若被 macOS 拦截（仅需一次）**：官方客户包采用 OpenFind 固定自签名证书（未经过 Apple 公证）。请关闭弹窗，进入 **“系统设置 → 隐私与安全性 → 安全性”**，点击 OpenFind 旁的 **“仍要打开”** 并确认 **“打开”**。*（该按钮仅在首次启动被拦截一次后出现。）*

### 方式二：从源码运行无界面 CLI 搜索

```bash
git clone https://github.com/GravityPoet/OpenFind.git && cd OpenFind
xcrun --sdk macosx swift build
xcrun --sdk macosx swift run OpenFind --search "ext:swift content:OpenFind" Sources/OpenFind/CLI
```

预期输出：

```text
/path/to/OpenFind/Sources/OpenFind/CLI/CLIRunner.swift
    ↳ /// Usage: OpenFind --search <query> [paths...] [options]
— 1 result(s) —
```

---

## 谁最适合立刻换用 OpenFind

- **macOS 研发与运维工程师**：在数百万文件目录里秒搜源码与日志、免解压直查 `.zip`/`.tar.gz` 与扫描 PDF、用 `g 命令` 直连 Ghostty/iTerm2/终端.app 跑脚本，合盖也能安心跑完长编译。
- **看重数据安全的重度效率用户**：每天高频复制密钥、账单与截图，既要顺手的 OCR 检索和粘贴栈，又拒绝明文落盘与云端上传，想用 1 个原生 App 清空菜单栏。
- **需要原生引擎的技术团队与商业厂商**：希望先审计高质量 Swift 6 搜索/OCR/剪贴板/电源管理源码，后续通过清晰的**商业双许可**进行闭源集成或专有分发。

---

## 许可与商业授权

OpenFind 采用开源与商业双许可模式：社区版基于 **[`AGPL-3.0-only`](./LICENSE)** 免费开源；需要闭源或专有授权的组织可向项目所有者申请单独的书面**商业许可**。

| 使用场景 / 权益 | 社区开源版（`AGPL-3.0-only`） | 商业许可（独立书面协议） |
| :--- | :--- | :--- |
| **个人与企业常规使用** | 遵循 AGPL-3.0 协议免费使用 | 遵循商业授权协议 |
| **嵌入闭源商业产品** | 需按 AGPL-3.0 开放组合作品源码 | **允许闭源集成**（免除 AGPL 传染义务） |
| **修改版私有分发 / 托管服务** | 需向交互用户提供对应源码（AGPL 第 13 条） | **可按约定免源码公开** |
| **OEM / 白标 / 企业私有扩展** | 不在 AGPL 授权范围内 | **可单独协商书面授权** |
| **知识产权清洁度** | 外部 PR 须签署 CLA 贡献者协议 | CLA 保障双许可权属清晰 |

**[联系获取商业授权](mailto:gravitypoet&#64;icloud.com?subject=OpenFind%20Commercial%20License%20Inquiry)**（gravitypoet&#64;icloud.com · GitHub：[@GravityPoet](https://github.com/GravityPoet)） · 使用交流、场景建议或团队评估欢迎前往 **[GitHub Discussions](https://github.com/GravityPoet/OpenFind/discussions)** ——完整说明见 [COMMERCIAL_LICENSE.md](./COMMERCIAL_LICENSE.md)。

- *法律与授权边界*：仅项目所有者签署的独立书面协议构成商业或商标授权；在签署保密或商业协议前请勿发送机密材料。详见 [LICENSE](./LICENSE)、[CONTRIBUTING.md](./CONTRIBUTING.md)、[CONTRIBUTOR_LICENSE_AGREEMENT.md](./CONTRIBUTOR_LICENSE_AGREEMENT.md) 与 [TRADEMARKS.md](./TRADEMARKS.md)。
- *隐私与兼容边界*：零遥测、零云端分析；书签、联系人、剪贴板历史、加密密钥与系统权限严格留在本地，不进入配置同步。网页搜索仅在你主动回车后交由浏览器打开，Sparkle 自动更新检查可随时关闭。仅支持运行 macOS 14+ 的 Apple 芯片（`arm64`）Mac。

---

## 进阶参考

<details>
<summary><strong>快速命令、全量搜索语法、终端直连与快捷键速查</strong></summary>

```text
# --- 快速搜索模式（命令后加空格）---
app Safari             # 只搜索应用；settings 蓝牙 只搜索系统设置
open Report-*.pdf      # 打开文件；输入前导空格也可直接筛文件
find Report            # 在 Finder 中定位
in 季度预算            # 转入全量搜索的正文检索
bm Swift               # 搜索 Safari/Chrome 书签；contacts 张三 搜索联系人
recent TextEdit        # 选择应用并查看其最近文档
~/Documents/*.pdf      # 目录导航与通配符匹配
calc (2+3)*4           # 科学运算与进制转换（回车复制结果）
define launch          # 本机词典摘要（回车打开系统词典）
web OpenFind           # 选择搜索引擎，仅在回车后打开浏览器
system lock            # 锁屏（需辅助功能权限）；screensaver / sleep
g pwd                  # 在选定的终端中直接执行命令

# --- 全量搜索语法 ---
*.pdf briefing          # 文件名包含 briefing 的 PDF
type:code openfind      # 匹配 openfind 的源码文件
regex:^Report-[0-9]+$   # 正则匹配文件名
content:"API_SECRET"    # 深层全文检索（代码、PDF、图片及压缩包内）
in:~/Projects           # 限定指定目录递归搜索
tag:Project;Important   # Finder 标签筛选
size:>10mb dm:today     # 文件大小与修改（dm:）/ 创建（dc:）日期筛选
report AND NOT draft    # 布尔运算：AND / OR / NOT

# --- 常用快捷键 ---
⌃⌥F                     # 快速搜索（可在“设置 → 搜索 → 触发方式”改为连按两次 ⌃）
⌃⌥C                     # 加密剪贴板历史
⌃⌥A                     # 防休眠开关
⇧⌘B                     # 原生标签页文件浏览器
⌥⌘K                     # 一键键盘锁
⌘1…9                    # 直接打开第 1–9 项快捷结果
⌘↩ / ⌥↩                # 在 Finder 显示 / 从快速搜索转入全量搜索
⌥⌘P                     # 开关全量搜索右侧预览栏
Tab / →  ·  ⇧Tab / ⌘←   # 进入文件夹或应用最近文档 · 返回上层
⌘Y / Space              # 快速搜索预览 / 全量搜索原生 Quick Look
```

**权限与终端说明**：首次使用 `contacts ` 会申请通讯录权限；Safari 书签与部分最近文档需完全磁盘访问权限；锁屏需辅助功能权限。终端前缀默认为 `g`（可在 **设置 → 搜索 → 在终端中运行** 改为任意英文字母），直接调用 **终端.app**、**Ghostty 1.3+** 与 **iTerm2 3+** 的原生脚本接口，不依赖 `.command` 文件关联，且 OpenFind 不保存你的命令历史；指定工作目录可用 `g cd /目标目录 && 命令`。

</details>

<details>
<summary><strong>CLI 命令行参数、源码打包与 Developer ID 公证</strong></summary>

来自 `CLIRunner.swift` 的实测参数列表：

```text
Usage: OpenFind --search <query> [paths...] [options]
  --content      搜索文件内容（默认只搜文件名）
  --both         同时匹配文件名或文件内容
  --regex        正则表达式匹配
  --wildcard     通配符匹配 (* ?)
  --word         全词匹配
  --fuzzy        模糊文件名匹配
  --case         区分大小写
  --hidden       包含隐藏文件（默认）
  --no-hidden    排除隐藏文件
  --packages     搜索 .app / .bundle 包内部（默认）
  --no-packages  排除包内部
  --deep         将缓存/日志/系统目录纳入索引
  --refresh      搜索前强制重建索引
  --timing       向 stderr 输出刷新/搜索/落盘耗时
  -h, --help     显示帮助并退出
```

从源码构建客户端或使用你自己的 Apple Developer ID 进行签名与公证：

```bash
# 构建原生 arm64 客户安装包（ZIP + DMG）
bash Scripts/build_customer_app.sh

# 维护者本机原子安装
bash Scripts/install_local_app.sh

# 可选：使用 Apple Developer ID 签名并公证
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
  NOTARIZE=1 \
  NOTARY_PROFILE="openfind-notary" \
  bash Scripts/build_app.sh
```

</details>

<details>
<summary><strong>架构设计与本地安全机制</strong></summary>

- **单向数据流架构**：基于 Swift 6 与 SwiftUI 构建，清晰划分 `Views -> State -> Engine -> Models`，并拆分独立的 `OpenFindBrowser` 模块实现 Finder 风格文件浏览器。
- **进程隔离正文提取**：压缩包目录遍历与流式提取（`bsdtar`、`gzip`、`bzip2`）及结构化回退路径运行在受限辅助进程（`LimitedProcess`）中，强制执行字节上限与 15 秒超时限制。
- **加固剪贴板密钥机制**：Apple Developer ID 签名版本将 AES-GCM 密钥存于 macOS 钥匙串；自签名客户构建使用位于 `0700` 目录内的用户独占（`0600`）本地密钥文件，避免每次版本更新反复弹出钥匙串授权提示。

</details>

---

<p align="center">
  <strong>准备好用 1 个轻量、私密的 Mac 应用替代 5 款日常工具了吗？</strong><br />
  <a href="https://github.com/GravityPoet/OpenFind/releases/latest/download/OpenFind.dmg"><strong>立即下载 OpenFind（macOS Apple 芯片 .dmg）</strong></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/GravityPoet/OpenFind/discussions">GitHub Discussions</a>
  &nbsp;·&nbsp;
  <a href="mailto:gravitypoet&#64;icloud.com?subject=OpenFind%20Commercial%20License%20Inquiry">商业授权咨询</a>
</p>

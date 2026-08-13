# 发现与决策：Mojave / 微信 3.8.10

## 需求
- 目标机器：540，SSH `zp@192.168.1.54`。
- 系统：macOS 10.14.6 Mojave。
- 微信：用户描述为 3.8.10，精确小版本和构建号待实机确认。
- 目标：开发适用于该机器和该微信构建的 WeChatTweak。

## 已知背景
- 当前 `10.14` 分支基于 `catalina` 提交 `084024c`。
- Catalina 分支运行时标识为 `2.3.7-28632+269341`，其 28632 支持不能在未核对实机前直接等同于用户所说的 3.8.10。
- 历史证据显示下载过的微信 `3.8.10.17` / build `28632` 为 universal，应用声明最低 macOS 10.13；这是背景线索，不是对 540 当前安装的确认。

## 研究发现
- SSH 免密连接成功。主机名为“zp的MacBook Pro e540”，用户 `zp`。
- 实机系统为 macOS 10.14.6，build `18G103`，Darwin 18.7.0，x86_64。
- 硬件为 `MacBookPro11,1`、Intel Core i7-4800MQ、4 核 8 线程、16 GB 内存。
- `/Applications/WeChat.app` 的精确版本为 `3.8.10.17`、build `28632`、`LSMinimumSystemVersion=10.13`。
- 主程序是 universal `x86_64 arm64`；其 x86_64 slice 在该 Intel/Mojave 主机运行。
- 正式应用主程序 SHA-256 为 `7aa01c9d1ec8d31c36890a99ad484e355a7c36dab761a658e52f8ad68f1b4f9b`。
- `/Applications/微信的副本.app` 也是 `3.8.10.17/28632`，主程序哈希与正式应用完全一致。
- 两份应用均未发现 `libWeChatTweakMenu.dylib`、WeChatTweak loader 或 `.wechattweak-backup`。
- 正式应用仍是 Tencent Developer ID 签名，`codesign --verify --deep --strict` 通过；副本的详细验证输出需要用精简命令补查。
- 正式微信 PID 300 正在正常运行，连同多个 WeChatAppEx 子进程；本轮未停止或修改进程。
- 主程序 load command 声明最低 macOS 10.13，SDK 14.5；因此微信本体与 Mojave 10.14.6 的本地二进制要求相容。
- “微信的副本”同样通过 `codesign --verify --deep --strict`，可作为未修改的隔离测试基线。
- 540 只有 Command Line Tools，路径 `/Library/Developer/CommandLineTools`，版本 `10.3.0.0.1.1562985497`。
- 远端编译器是 Apple LLVM 10.0.1、Swift 5.0.1，SDK 为 `MacOSX10.14.sdk`；没有完整 Xcode。
- 根卷可用空间约 313 GiB；每份微信应用约 827 MiB，隔离验证空间充足。
- 当前 Catalina `dist` 产物的 x86_64 deployment target 是 10.15，不能作为 Mojave 交付物直接运行。
- 当前 `Package.swift` tools version 5.3，而 540 只有 Swift 5.0.1；不能依赖远端 `swift build`，需要 raw `swiftc` 构建或降低 manifest tools version。
- `WeChatTweakMenu.m` 使用 `NSWorkspaceOpenConfiguration` 和 `openApplicationAtURL:configuration:completionHandler:`，这组 API 从 macOS 10.15 才可用，是 Mojave 适配的明确代码阻塞点。
- Mojave 可用的替代接口是旧 `NSWorkspace` 启动 API配合 `NSWorkspaceLaunchNewInstance`；需要实现并用 10.14 deployment target 严格编译验证。
- 540 的 28632 主程序静态字符串确认存在 `FFProcessReqsvrZZ`、`MMMessageCellView`、`MessageData`。
- 当前 LegacyRecallMarker 依赖的 selector 均存在：`DelRevokedMsg:msgData:`、`populateWithMessage:`、`notifyAddRevokePromptMsgOnMainThread:msgData:`、`notifyDelMsgOnMainThread:msgData:isRevoke:`、`notifyAddMsgOnMainThread:msgData:`、`GetMsgData:localId:`、`ModifyMsgData:msgData:`、`avatarImgView`、`isSendFromSelf`、`mesSvrID`、`mesLocalID`。
- 主程序符号表未导出这些 Objective-C class symbols，但类名和 selector 的静态存在足以支持继续做运行时隔离验证，不能单独证明 Hook 行为成功。
- 540 的完整 `make test TEST_APP="/Applications/微信的副本.app"` 已通过：Swift 5.0 编译、Objective-C 编译、签名、LegacyRecallMarkerHarness、10.14 warnings-as-errors API 审计和 dry-run 全部成功。
- dry-run 对 28632 匹配 0 个静态 target group，并报告 x86_64 loader `1 to inject`；证明 x86-only 架构选择生效，没有要求或修改 arm64 slice。
- 最终 x86 CLI SHA-256 为 `9519e2911d0a0f261abe1bd56d9fc5cdfe6b0c140d33840c02636c6d8b5dacd4`，Mach-O minos/sdk 都是 10.14，严格签名通过。
- 最终 x86 dylib SHA-256 为 `d709d51fe749b923a01805a0b6ec99e6449ff9070c92bf409519c25022531b86`，Mach-O minos/sdk 都是 10.14，严格签名通过。
- CLI 已在 Mojave 实际执行 `--help` 和 28632 dry-run，说明其 Swift 5.0 运行库依赖可在 540 解析。
- dry-run 后正式应用与副本主程序仍保持原 SHA-256 `7aa01c...f1b4f9b`，均无 runtime 或 backup 文件。
- 首次写入隔离副本时，x86-only loader 注入、运行库复制、深度签名和幂等 dry-run 均成功；x86 slice 有 loader，arm64 slice 无 loader，正式应用保持原样。
- 首次内部备份 `/Applications/微信的副本.app/Contents/MacOS/WeChat.wechattweak-backup` 被 `codesign --deep` 改为 ad-hoc 签名，哈希变成 `139acb...`，且长度/字节不同于腾讯原版。这证明 app 内 Mach-O 不是可靠的字节级备份位置。
- 新方案通过 `Backup.create` 把备份放到 `.app` 同级目录；深度签名不会遍历该文件，后续必须验证其 SHA-256 与正式原版 `7aa01c...` 完全一致。
- 从正式腾讯签名应用重建干净副本后，修复版再次安装成功。包外备份 SHA-256 为 `7aa01c...f1b4f9b`，与正式原版 `cmp` 完全一致，并保留 Tencent Developer ID 签名。
- 修复版副本深度签名通过；x86_64 slice 含 `@executable_path/libWeChatTweakMenu.dylib`，arm64 slice 不含该 loader；幂等 dry-run 报告 `0 to inject, 1 already injected`。
- 两次 `open -n` 启动均在统一日志中确认修复版 dylib 已加载，并打印 `[WeChatTweak] WeChat 28632 recall and avatar hooks installed`（PID 3949、3997）。
- 最初两个未加多开 Hook 的新进程很快退出，PID 集合轮询未能在 1 秒窗口捕获；崩溃报告数量保持 `4 -> 4`，因此不是新崩溃。这促成了对 28632 单实例路径的适配。
- 现有 4 份崩溃报告均为 2026-08-12 的旧产物，明确原因是旧 dylib 引用了 Mojave 不存在的 `_OBJC_CLASS_$_NSWorkspaceOpenConfiguration`。本次源码已移除该符号，今天没有新增 crash。
- 历史 `1.5.0` 多开实现同时 Hook `CUtility +HasWechatInstance` 与 `NSRunningApplication +runningApplicationsWithBundleIdentifier:`；后者会让微信只看到当前进程。
- 28632 主程序仍包含 `NSRunningApplication` 的 `runningApplicationsWithBundleIdentifier:` selector，但 `CUtility` 已没有 `HasWechatInstance` 方法；因此不能照搬旧 Hook，应只移植仍有静态证据的系统 API Hook。
- 28632 的 `WeChatInstance` 协议元数据只显示 `sharedInstance` 和登录状态等接口，没有发现可作为单实例守卫的对应方法。
- 新增多开 Hook 后，PID 4490 在 8 秒观察点仍持续运行并加载目标 dylib；最终 PID 4768 也完成多开 Hook、撤回 Hook 和 Tweak 菜单安装。用户确认之后的窗口关闭是手动操作，不是应用自行退出，因此多开实机验证通过。
- 最终验证期间崩溃报告仍为 `4 -> 4`，没有产生本次运行的新崩溃。
- 按用户要求重新做了无人干预复测：在没有既存 WeChat 进程时依次启动两个“微信的副本”实例，PID 4873 与 4888 同时存活满 30 秒，均通过 `lsof` 确认加载目标 dylib。
- 两个复测实例分别记录多开 Hook、撤回 Hook 和 Tweak 菜单安装日志，共六项运行时证据；崩溃报告仍为 `4 -> 4`。复测结束后仅按精确 PID 和可执行路径关闭本轮两个进程，清理确认通过。
- 最终产物哈希：CLI `5a798bc809c0b550c571c6f7bc7a06a33164b7853b533561007eebd17a9ab69f`；菜单 dylib `de3e23cd71016cc376af825a612bd0241c57ba380661e14b556b3f419704fbeb`。本地与 540 构建产物一致。
- 最终副本签名验证通过；x86_64 slice 的 runtime loader 数为 1，arm64 slice 为 0。正式微信与包外备份主程序哈希仍同时为 `7aa01c...f1b4f9b`，且逐字节一致。

## 技术决策
| 决策 | 理由 |
|------|------|
| 优先复用 LegacyRecallMarker 的 Objective-C 动态运行时 | 3.8.x 保留旧消息服务和聊天气泡接口，避免固定地址补丁 |
| 保留 build guard | 防止显示版本相近但内部 ABI 不同导致崩溃 |
| 先验证 10.14 API 可用性再改 deployment target | 仅修改版本数字不能补齐 Mojave 缺失的 SDK/API |
| 最终采用 540 原生 x86_64 构建 | 用户确认不需要 arm64；原生 Swift 5.0.1/SDK 10.14 能给出最直接的 Mojave 运行兼容证据 |
| 仅为当前 CLI 架构注入 loader | 保留微信 arm64 slice 原样无 loader，避免 x86-only dylib 破坏应用在其他架构上的装载关系 |
| 28632 不添加静态地址补丁 | `config.json` 对 28632 targets 为空，撤回由有 build guard 的 Objective-C runtime 提供 |
| 28632 多开仅 Hook `NSRunningApplication` 查询 | 该 selector 在实机主程序中存在；缺失的 `CUtility +HasWechatInstance` 不做盲目 Hook |

## 遇到的问题
| 问题 | 解决方案 |
|------|---------|
| 当前分支没有历史规划文件 | 为 `10.14` 适配创建独立规划文件，不从 2141 分支复制无关的大量诊断记录 |
| 首轮远程签名输出过长，后半段工具链信息被截断 | 改用无 verbose 的结果码与定向字段，避免重复输出全部嵌套签名 |
| `.bashrc` 引用不存在的 Homebrew/perlbrew，SSH 每次打印告警 | 不依赖这些环境；显式使用系统 `/usr/bin`、`xcrun` 和绝对工具路径 |
| 第一次 10.14 严格编译审计在 `-c` 模式传入 `-framework AppKit`，触发 unused linker argument | 移除链接参数后重跑编译；这是审计命令错误，不是源码错误 |
| 本机 `/Library/Developer/CommandLineTools` 的 Swift 编译器为 `swiftlang-6.0.3.1.10`，SDK Foundation 模块由 `swiftlang-6.0.3.1.5` 构建，导入 Foundation 失败 | 这是本机构建环境不一致；先寻找匹配 SDK/Xcode，不把它误判成 10.14 源码失败 |
| 本机改用 SDK 14.5 仍因 Swift 5.10 模块与 Swift 6.0.3 编译器不匹配而失败 | 不继续枚举不匹配 SDK；改在 540 原生构建 x86_64 |
| 本机 clang + SDK 14.5 也出现重复 `SwiftBridging` modulemap | 与 Swift 失败同属本机 CLT 安装不一致；不再作为源码兼容性证据，使用 540 原生工具链 |
| 540 Swift 5.0 首次编译指出 computed property 隐式返回不受支持 | 已全局检查并为 `changedBinaries`、`hasChanges` 增加显式 `return` |
| 第二轮 Swift 5.0 编译继续发现普通函数隐式返回 | 已补齐 `report`、`littleEndian` 与 Patcher 字节/十六进制 helper 的显式 `return`；第三轮 Swift 编译成功 |
| 540 原生 x86_64 CLI 与 dylib 已成功构建并 ad-hoc 签名 | 说明 Swift 5.0.1 / clang 10 / SDK 10.14 的源代码构建路径成立 |
| Mojave 上 LegacyRecallMarkerHarness 通过 | 远端日志显示 28632 recall/avatar hooks installed；远端删除、标记、UI label、自己撤回和提示抑制模拟均通过 |
| 严格 Objective-C 审计发现未使用的 `WCTSendObjectWithObject` | 该 helper 无调用，删除后重跑审计 |
| 更新规划阶段时一次 apply_patch 上下文不匹配 | 补丁未应用；重新读取后使用精确上下文更新，不丢失记录 |
| app 内 `.wechattweak-backup` 被深度签名改写 | 将备份移到 app 包外，并用正式腾讯签名应用重新生成干净副本后复测 |
| `open -n` 进程加载 Hook 后快速正常退出 | 无新 crash；调查 28632 单实例守卫并决定移植旧版多开 Hook，不能把“成功加载”误报为持续运行 |

## 资源
- 本地仓库：`/Volumes/DATA/GIT/WeChatTweak`
- 目标分支：`10.14`
- 远端机器：`zp@192.168.1.54`

## 视觉/浏览器发现
- 本阶段未使用视觉或浏览器输入。

---
*重要远端证据和每两次查看后的关键发现追加到本文件。*

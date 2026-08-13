# 进度日志：Mojave / 微信 3.8.10

## 会话：2026-08-13

### 阶段 1：实机盘点与兼容边界
- **状态：** complete
- **开始时间：** 2026-08-13
- 执行的操作：
  - 确认当前分支为 `10.14`，HEAD 为 `084024c`。
  - 读取 `planning-with-files-zh` 技能完整说明。
  - 发现当前分支没有规划文件，按技能要求创建本任务专用文件。
  - 通过免密 SSH 连接 540，确认系统、硬件和微信精确构建。
  - 对正式微信和“微信的副本”执行只读版本、架构、哈希、loader 与签名盘点。
  - 确认远端 CLT 10.3、Swift 5.0.1、SDK 10.14 和可用磁盘空间。
  - 初步审查菜单运行时，定位 `NSWorkspaceOpenConfiguration` 这一 10.15-only API。
  - 在 540 主程序中静态确认 28632 Legacy Hook 所需类名和 selector 全部存在。
- 创建/修改的文件：
  - `task_plan.md`
  - `findings.md`
  - `progress.md`

### 阶段 2：方案设计
- **状态：** complete
- 执行的操作：
  - 严格以 deployment target 10.14 编译菜单源码，确认唯一阻塞为 10.15-only NSWorkspace API。
  - 确定交叉构建 universal 产物与 Mojave 实机运行验证方案。

### 阶段 3：实现
- **状态：** complete
- 执行的操作：
  - 将构建目标降到 macOS 10.14，并只构建 x86_64。
  - 将多开入口改为 Mojave 可用的 NSWorkspace API。
  - 让 DylibInjector/MenuInstaller 只处理当前 x86_64 主机架构。
  - 补齐 Swift 5.0 语法兼容并移除未使用 Objective-C helper。
  - 更新 README 的 540/Mojave 隔离副本流程。

### 阶段 4：隔离测试与实机验证
- **状态：** complete
- 执行的操作：
  - 在 540 原生完成 x86 构建、严格编译、Harness、签名与 dry-run。
  - 将远端生成的 x86 产物同步回仓库 `dist/`。
  - 首次安装到隔离副本成功，但发现 app 内备份被深度签名改写。
  - 新增包外 Backup 工具，准备从正式原版重建副本后复验。
  - 从正式应用重建副本，确认包外备份在深度签名后仍逐字节等于腾讯原版。
  - 两次启动副本均确认 dylib 加载和 28632 Hook 安装，无新增 crash；进程随后因单实例路径快速退出。
  - 对照 `1.5.0` 多开实现与 28632 元数据，确定只移植仍存在的 `NSRunningApplication` 查询 Hook，不移植已消失的 `CUtility +HasWechatInstance`。
  - 新增多开 Hook/Harness 与菜单安装日志；在 540 副本上确认第二实例、撤回 Hook、多开 Hook 和菜单安装。用户确认最终窗口由其手动关闭。
  - 重新执行无人干预复测：两个全新副本实例同时存活满 30 秒，六项 Hook/菜单日志齐全，无新增 crash，随后按精确 PID 清理。

### 阶段 5：交付
- **状态：** complete
- 执行的操作：
  - 将最终 540 原生产物同步回 `dist/`，核对本地与远端 SHA-256 一致。
  - 核对两个产物均为 x86_64、minos/sdk 10.14 且严格签名通过。
  - 核对副本深度签名、x86/arm loader、包外备份和正式微信原始哈希。
  - 完成 README、操作手册、最终 diff 和独立 `10.14` 分支提交准备。

## 测试结果
| 测试 | 输入 | 预期结果 | 实际结果 | 状态 |
|------|------|---------|---------|------|
| 分支确认 | `git status` / `git branch -avv` | 位于独立 Mojave 分支 | `10.14` @ `084024c` | 通过 |
| SSH 与实机身份 | `zp@192.168.1.54` | Mojave 10.14.6 Intel 机器 | `18G103` / x86_64 / MacBookPro11,1 | 通过 |
| 微信精确版本 | 正式应用 Info.plist | 确认 3.8.10 的构建号 | `3.8.10.17` / `28632` / min 10.13 | 通过 |
| 干净基线 | 正式应用与副本 | 未注入、可恢复、哈希可比 | 两者 SHA-256 相同；正式应用深度签名通过 | 通过 |
| 副本签名 | `codesign --verify --deep --strict` | 保持腾讯原始签名 | 返回 0 | 通过 |
| Mojave 工具链 | CLT/clang/swift/SDK | 能明确选择构建策略 | CLT 10.3 / clang 10.0.1 / Swift 5.0.1 / SDK 10.14 | 通过 |
| Mojave 原生完整测试 | `make test` + 副本 dry-run | 编译、Harness、API 审计和 dry-run 成功 | exit 0；loader 仅 x86_64 1 to inject | 通过 |
| x86 产物最低系统 | `otool -l` | minos 10.14 | CLI 与 dylib 均 minos/sdk 10.14 | 通过 |
| 包外备份 | 深度签名前后 SHA/cmp/codesign | 保留原版字节和签名 | SHA 与正式原版相同，cmp 通过，Tencent Developer ID 保留 | 通过 |
| 实际 dylib/Hook 加载 | 两次 `open -n` + unified log | 加载 Mojave dylib并安装 28632 Hook | PID 3949/3997 均记录 hooks installed，无新增 crash | 通过 |
| 多开与菜单运行时 | `open -n` 副本 + 进程/dylib/统一日志 | 第二实例加载并安装 Hook/菜单 | PID 4490 观察点仍运行；PID 4768 三项日志齐全，后由用户手动关闭 | 通过 |
| 无人干预双实例复测 | 两个全新副本实例，连续观察 30 秒 | 两个进程持续运行且均加载 Hook/菜单 | PID 4873/4888 均存活；六项日志齐全；crash 4→4 | 通过 |

## 错误日志
| 时间戳 | 错误 | 尝试次数 | 解决方案 |
|--------|------|---------|---------|
| 2026-08-13 | 恢复命令找不到 `task_plan.md`、`findings.md`、`progress.md` | 1 | 确认分支后为新任务创建文件 |
| 2026-08-13 | 远程 `codesign --verbose=2` 输出过长导致后续工具链段落被截断 | 1 | 后续使用精简签名结果和独立工具链命令 |
| 2026-08-13 | 10.14 严格单文件编译把 `-framework AppKit` 视为未使用链接参数 | 1 | 从 `-c` 命令移除链接参数后重跑 |
| 2026-08-13 | 本机 Swift compiler 与 SDK swiftmodule 小版本不一致，Foundation 无法导入 | 1 | 盘点可用 Xcode/SDK；必要时使用双机构建并合并 slice |
| 2026-08-13 | 本机 SDK 14.5 同样无法被当前 Swift 6 编译器导入 | 1 | 停止本机 Swift 构建，转为 540 原生 x86_64 构建 |
| 2026-08-13 | 本机 clang 也受重复 SwiftBridging modulemap 影响 | 1 | 停止本机构建，改在目标 Mojave 机器完成全部编译测试 |
| 2026-08-13 | 540 Swift 5.0 编译缺少 computed property 显式 return | 1 | 为两个单表达式 computed property 补显式 return 后重跑 |
| 2026-08-13 | Swift 5.0 第二轮发现普通函数隐式 return | 2 | 全局检查并补齐剩余显式 return；第三轮 Swift 构建通过 |
| 2026-08-13 | Objective-C warnings-as-errors 发现未使用 helper | 1 | 删除无调用的 `WCTSendObjectWithObject` |
| 2026-08-13 | 更新阶段状态的 apply_patch 上下文不匹配 | 1 | 重新读取规划文件并拆成精确小补丁 |
| 2026-08-13 | app 内主程序备份被 `codesign --deep` 改写为 ad-hoc 签名 | 1 | 改为 app 包外备份，并重建隔离副本复验字节级哈希 |
| 2026-08-13 | 多开 Harness 以指针相等判断当前进程，实际 API 返回不同包装对象 | 1 | 改为比较 `processIdentifier` 后重跑 |
| 2026-08-13 | SSH 下 `osascript` 无辅助功能权限，不能读取 PID 4490 菜单栏 | 1 | 不改系统隐私设置；增加菜单安装日志作为非侵入验证点 |
| 2026-08-13 | 最终进程在 10 秒检查前退出，一度误判为单实例仍未绕过 | 1 | 用户确认窗口是手动关闭；更正结论，多开验证通过 |
| 2026-08-13 | 显式 `git add` 首次写错 Backup.swift 目录 | 1 | 未提交；核对文件清单后重新暂存 |
| 2026-08-13 | 显式加入已跟踪 `dist` 时 Git 返回 ignore 提示 | 1 | `git status`/`git ls-files` 确认产物和其余任务文件均已进入 index |

## 五问重启检查
| 问题 | 答案 |
|------|------|
| 我在哪里？ | 阶段 4：540 应用副本安装与运行验证 |
| 我要去哪里？ | 完成副本验证后审查并交付 |
| 目标是什么？ | 为 540/Mojave 10.14.6/实机微信 3.8.10 开发精确兼容版本 |
| 我学到了什么？ | 540 是 28632 干净基线，x86 minos 10.14 产物可原生构建和运行 |
| 我做了什么？ | 完成源码适配、Mojave 原生构建、Harness、严格审计与 dry-run |

---
*每个阶段完成后或遇到错误时更新。*

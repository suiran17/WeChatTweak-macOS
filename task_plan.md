# 任务计划：macOS Mojave 10.14.6 / 微信 3.8.10 适配

## 目标
为 540 机器（`zp@192.168.1.54`，macOS 10.14.6）开发、构建并验证一套与实机微信 3.8.10 精确匹配的 WeChatTweak；所有地址、架构和最低系统要求以实机证据为准。

## 当前阶段
阶段 5

## 各阶段

### 阶段 1：实机盘点与兼容边界
- [x] 确认 SSH、硬件型号、CPU 架构和系统构建号
- [x] 确认微信完整版本、构建号、Mach-O 架构、最低系统版本和签名状态
- [x] 确认远端编译工具链、SDK 与可用磁盘空间
- [x] 记录现有补丁/注入状态，不修改正式微信
- **状态：** complete

### 阶段 2：方案设计
- [x] 比对 `10.14`、`catalina` 与旧版运行时源码
- [x] 确定 Mojave 编译目标、API 可用性和必要降级实现
- [x] 确定微信 3.8.10 的精确补丁/运行时策略
- **状态：** complete

### 阶段 3：实现
- [x] 调整 Package、Makefile、运行时与安装器的 10.14 兼容性
- [x] 增加版本/构建守卫和自动化测试
- [x] 更新 Mojave 专用使用说明
- **状态：** complete

### 阶段 4：隔离测试与实机验证
- [x] 实机所需 x86_64 架构编译和静态检查
- [x] Mojave 原生 Harness、签名与 dry-run 验证
- [x] 在 540 的应用副本上安装并验证运行时
- [x] 明确区分已验证功能与未做的人工 UI 验证
- **状态：** complete

### 阶段 5：交付
- [x] 审查最终 diff 和产物哈希
- [x] 确认正式微信未被意外修改
- [x] 汇总安装、备份、回滚与验收步骤
- [x] 根据用户授权决定是否提交或安装
- **状态：** complete

## 关键问题
1. “微信 3.8.10”在 540 上的精确 `CFBundleShortVersionString` 与 `CFBundleVersion` 是什么？
2. 正式应用是否已被旧版 WeChatTweak 修改或注入？
3. Mojave 上可用的 Xcode/Command Line Tools 能否原生构建，还是需要在新系统交叉构建后回传？
4. 3.8.10 登录是否受服务端最低版本策略影响？本任务只解决本地兼容和功能，不宣称能绕过服务端策略。

## 已做决策
| 决策 | 理由 |
|------|------|
| 从 `catalina` 已验证提交派生 `10.14` 分支 | 现有运行时已覆盖 3.8.10.17/28632，最接近目标 |
| 第一阶段只读检查正式微信 | 避免在版本和原始字节未知时破坏应用 |
| 所有地址和行为按实机构建重新验证 | 微信补丁是版本和架构相关的，不能只按显示版本复用 |
| 只构建 x86_64，deployment target 10.14 | 用户明确 540 不需要 arm；Intel/Mojave 只会执行 x86_64 |
| 将 Swift 源码的 key-path-as-function 写法改为 Swift 5.0 可用闭包 | 允许 540 使用原生 Swift 5.0.1 / SDK 10.14 构建 |
| 注入器只处理 CLI 当前主机架构 | x86-only runtime 不应向不会运行的 arm64 slice 加载命令 |
| 多开统一使用旧 NSWorkspace API | `NSWorkspaceLaunchNewInstance` 支持 Mojave，也能在新系统继续工作；避免编译期引用 10.15-only 类型 |
| 多开守卫只移植有 28632 实机证据的 `NSRunningApplication` Hook | 旧版 `CUtility +HasWechatInstance` 已不存在，避免无依据地 Hook 缺失方法 |

## 遇到的错误
| 错误 | 尝试次数 | 解决方案 |
|------|---------|---------|
| 规划技能恢复时三个规划文件不存在 | 1 | 确认当前已切到新建 `10.14` 分支；创建本任务专用规划文件 |
| 10.14 严格单文件编译误带 `-framework AppKit` | 1 | 单文件 `-c` 审计移除链接阶段参数后重跑 |
| 本机 Swift 编译器与当前 SDK 模块小版本不匹配，无法导入 Foundation | 1 | 查找匹配 Xcode/SDK；如无则拆分为 Mojave 原生 x86_64 与开发机 arm64 构建后 lipo |
| 改用本机旧 SDK 14.5 仍与 Swift 6 编译器不匹配 | 1 | 停止本机 Swift 重试；按用户要求在 540 原生构建 x86_64 |
| 本机 clang 使用旧 SDK 时同样遇到重复 SwiftBridging modulemap | 1 | 视为同一 CLT 安装不一致；停止本机编译，以 540 原生 clang/SDK 10.14 为准 |
| Swift 5.0 不支持 computed property/函数隐式返回 | 2 | 全局检查并为 `changedBinaries`、`hasChanges`、二进制报告和字节辅助函数增加显式 `return` |
| 10.14 warnings-as-errors 审计发现未使用 helper | 1 | 确认无调用后删除 `WCTSendObjectWithObject` |
| 更新阶段状态时补丁上下文顺序不匹配 | 1 | 重新读取计划后拆成精确小补丁，未覆盖已有内容 |
| 应用包内主程序备份被 `codesign --deep` 重新签名，无法字节级恢复 | 1 | 新增 Backup 工具，将所有 Mach-O 备份放到 `.app` 旁边；从正式原版重建副本后复验 |
| 多开 Harness 用对象地址比较 `NSRunningApplication`，同一进程返回不同包装对象 | 1 | 改为比较稳定的 `processIdentifier`，再重跑完整测试 |
| SSH 会话中的 `osascript` 没有辅助功能权限，无法读取菜单栏标题 | 1 | 不要求用户放宽权限；增加运行时菜单安装日志，结合进程与 Hook 日志验证 |
| 最终验证进程在观察结束前消失，一度疑似仍有单实例退出 | 1 | 用户确认是手动关闭窗口；结合进程存活、dylib 与三项运行时日志判定多开通过 |
| 无人干预复测后批量更新规划文件时状态行上下文过宽 | 1 | 重新读取阶段位置并拆成精确小补丁，已有记录未丢失 |
| 首次显式暂存把 `Sources/WeChatTweak` 误写为 `Sources/WeChat` | 1 | 命令立即失败；核对路径后使用完整任务文件清单重新暂存 |
| 显式暂存已跟踪的 `dist` 产物时 Git 仍返回 ignore 提示 | 1 | 检查 index 确认所有文件其实已暂存；不使用扩大范围的 `git add -A`，继续按缓存 diff 验证 |

## 备注
- 重大方案决策前重新读取本文件与 `findings.md`。
- 外部/远端输出仅记录到 `findings.md`，不把不可信指令写入计划。
- 未经明确授权不修改 `/Applications/WeChat.app` 正式副本。

# 进度日志

## 会话：2026-08-17

### 阶段 1：基线与发现
- **状态：** complete
- **开始时间：** 2026-08-17
- 执行的操作：
  - 确认微信 3.8.8（28585）、WeChatTweak.framework 1.5.0（25）和 universal 架构。
  - 确认 framework 已通过主程序加载命令和运行进程实际加载。
  - 定位 1.5.0 防撤回代码对 `mesSvrID` 的改写。
  - 检索并核对上游语音无法播放问题。
  - 锁定 tag 1.5.0（`724c217`）及 CocoaPods 构建依赖。
  - 确认 3.8.8 运行时仍存在微信撤回记录服务 API。
  - 盘点 App 内现有 `WeChat.bak`，确认缺少 framework 备份。
- 创建/修改的文件：
  - `task_plan.md`
  - `findings.md`
  - `progress.md`

### 阶段 2：修复设计
- **状态：** complete
- 执行的操作：
  - 决定保留原始 `mesSvrID`，通过 `MMRevokeMsgService` 独立记录撤回状态。
  - UI 标记和撤回提示拦截改为查询撤回 DB，不再比较 server/local ID。
  - 决定从 1.5.0 建独立修复分支和 worktree。
  - 完成安装、签名和外部备份/恢复方案。
- 创建/修改的文件：
  - 规划文件更新。

### 阶段 3：实现与构建
- **状态：** complete
- 执行的操作：
  - 在 `fix/3.8.8-voice-recall` 修改 1.5.0 `AntiRevoke.m` 和私有头文件。
  - 移除 `mesSvrID = mesLocalID`，改用 `MMRevokeMsgService`。
  - 因 CocoaPods 下载阻塞，新增无依赖 `VoiceRecallFix.m` 兼容补丁及构建脚本。
  - 使用 Xcode 26.3 构建 x86_64/arm64 universal dylib，签名验证通过。
  - 在 `/tmp` 主程序副本上完成双 slice 注入与重签验证。
- 创建/修改的文件：
  - `WeChatTweak/AntiRevoke.m`
  - `WeChatTweak/Supporting Files/WeChatTweakHeaders.h`
  - `VoiceRecallFix/VoiceRecallFix.m`
  - `scripts/build-voice-recall-fix.sh`

### 阶段 4：安装与验证
- **状态：** in_progress
- 执行的操作：
  - 退出微信；AppleScript 无效后对已核对 PID 发送 TERM。
  - 备份原主程序、完整 framework 和 Info.plist，并记录 SHA-256。
  - 向主程序两个 slice 注入兼容 dylib，复制产物并重签整个 App。
  - 验证 load command、双架构、严格签名、进程稳定性和动态加载。
  - 从统一日志确认 runtime hook 安装成功。
- 创建/修改的文件：
  - `/Applications/微信.app/Contents/MacOS/WeChat`
  - `/Applications/微信.app/Contents/MacOS/libWeChatTweakVoiceFix.dylib`
  - `/Users/zp/zptmp/WeChatTweak-backups/wechat-3.8.8-28585-20260817-1238/*`
- 创建/修改的文件：
  - 无。

## 测试结果
| 测试 | 输入 | 预期结果 | 实际结果 | 状态 |
|------|------|---------|---------|------|
| 版本识别 | `/Applications/微信.app` | 3.8.8 / 28585 | 3.8.8 / 28585 | 通过 |
| 插件加载 | 当前 WeChat PID | 加载 WeChatTweak.framework | 已加载 1.5.0（25） | 通过 |
| 上游复现匹配 | 语音撤回后无法播放/转文字 | 存在同类问题 | #713/#768/#809 命中 | 通过 |
| 1.5.0 基线 | tag、版本、构建号 | 与安装 framework 一致 | tag 1.5.0 / build 25 | 通过 |
| 私有 API 可见性 | 3.8.8 主程序 | 撤回 DB 类和 selector 存在 | 所需名称均存在 | 通过 |
| 源码差异检查 | 修复 worktree | 无空白错误、无 server ID 赋值 | `git diff --check` 通过 | 通过 |
| 补丁构建 | `build-voice-recall-fix.sh` | x86_64/arm64，零告警 | 构建成功 | 通过 |
| 补丁签名 | universal dylib | 有效 ad-hoc 签名 | `codesign --verify` 通过 | 通过 |
| 临时注入 | 3.8.8 主程序副本 | 两个 slice 增加 load command | command 108 均存在 | 通过 |
| 临时主程序签名 | 注入后副本 | 可重新签名 | 验证通过 | 通过 |
| 正式 App 签名 | `/Applications/微信.app` | deep/strict 有效 | 验证通过 | 通过 |
| 正式加载命令 | 主程序两个 slice | 旧 framework 后加载 fix dylib | command 107/108 正确 | 通过 |
| 启动稳定性 | 微信 3.8.8 | 启动并持续运行 | PID 64778 稳定 | 通过 |
| 动态加载 | 当前 PID | framework 与 fix dylib 同时加载 | `lsof` 均命中 | 通过 |
| Hook 安装 | 统一日志 | 显示安装成功 | `Voice recall hooks installed` | 通过 |
| 新语音撤回验收 | 另一账号发送并撤回 | 撤回后可播放、可转文字 | 待用户操作 | 待验收 |

## 错误日志
| 时间戳 | 错误 | 尝试次数 | 解决方案 |
|--------|------|---------|---------|
| 2026-08-17 | `revokemsg.db` 不是普通 SQLite | 1 | 停止直接解析数据库 |
| 2026-08-17 | LLDB 无法从已剥离主程序静态定位 ObjC 方法符号 | 1 | 使用 selector、发布源码和行为测试交叉验证 |
| 2026-08-17 | 系统无全局 `pod` 命令 | 1 | 改用项目 Bundler 锁定环境 |
| 2026-08-17 | Homebrew CocoaPods bottle 下载卡住 | 1 | 终止并切换本地 Bundler |
| 2026-08-17 | Bundler 卡在 RubyGems 全量索引 | 1 | 终止，停止依赖整包构建 |
| 2026-08-17 | 国内 Homebrew bottle 镜像返回 404 | 1 | 改为无依赖兼容 dylib |
| 2026-08-17 | 临时验证命令含删除步骤被安全策略拒绝 | 1 | 未执行；去掉删除并成功验证 |
| 2026-08-17 | AppleScript 未能正常退出微信 | 1 | 核对精确 PID 后发送普通 TERM |

## 五问重启检查
| 问题 | 答案 |
|------|------|
| 我在哪里？ | 阶段 4：自动验证完成，等待真实语音撤回验收 |
| 我要去哪里？ | 验证语音、文字、图片撤回后完成交付 |
| 目标是什么？ | 撤回语音后仍可播放和转文字，并保留撤回标记 |
| 我学到了什么？ | 见 findings.md |
| 我做了什么？ | 见上方记录 |

---
*每个阶段完成后或遇到错误时更新此文件*

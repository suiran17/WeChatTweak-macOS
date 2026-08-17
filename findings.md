# 发现与决策

## 需求
- 微信 3.8.8 中，对方撤回的语音文件仍存在，但语音不能播放，也不能转文字。
- 修复后应保留防撤回效果，同时恢复语音播放和转文字。

## 研究发现
- 当前运行 App 是 `/Applications/微信.app`，版本 3.8.8，构建号 28585，主程序为 x86_64/arm64 universal。
- 主程序加载了 `@executable_path/WeChatTweak.framework/WeChatTweak`；当前进程也实际映射了该 framework。
- 已安装 framework 为 WeChatTweak 1.5.0（build 25），x86_64/arm64 universal。
- 1.5.0 的 `AntiRevoke.m` hook `DelRevokedMsg:msgData:`，对对方消息执行 `messageData.mesSvrID = messageData.mesLocalID` 后写回并刷新。
- UI 通过 `mesSvrID == mesLocalID` 判断撤回标记，因此消息身份字段兼做了撤回状态。
- 微信主程序包含 `playVoiceWithMessage:`、`transcribeVoiceMessage:`、`downloadVoiceWithMessage:` 等共享 `MessageData` 的语音入口。
- 用户确认语音文件未删除，但播放与转文字同时失败；这强烈指向消息 ID/元数据关联失效，而非文件删除。
- 上游 #713、#768、#809 报告相同问题，均未提供代码修复，只因长期无活动关闭。
- 当前仓库 2.x `config.json` 不支持 28585，但这不影响已注入的旧 framework；两套实现应分开处理。
- WeChatTweak 1.5.0 的准确发布提交为 `724c2177105d0dce227c947a554cc77a7c6eec5a`，项目版本 1.5.0（25）。
- 1.5.0 使用 Xcode workspace 和 CocoaPods，锁定 JRSwizzle 2.0.0、GCDWebServer 3.5.4、fishhook 0.2；当前系统没有全局 `pod` 命令。
- 3.8.8 主程序仍包含 `MMRevokeMsgService`、`MMRevokeMsgDB`、`RevokeMsgItem`、`insertRevokeMsg:`、`getRevokeMsg:`、`svrId`、`createTime` 等运行时名称。
- App 内存在 `WeChat.bak` 主程序备份，但没有发现 framework 备份；安装前必须另建完整 framework 备份。
- Homebrew GHCR bottle 下载在 744KB 后长期无进展；RubyGems 全量索引也无下载进展；国内三个 Homebrew 镜像尚未同步当前 bottle。
- Homebrew 自带 portable Ruby 4.0.1 可用，但继续拉取 CocoaPods 仍依赖受阻网络索引。
- 兼容补丁 dylib 已使用 Xcode 26.3 编译为 x86_64/arm64 universal，最低系统 10.12，ad-hoc 签名验证通过。
- `insert_dylib` 是 x86_64 工具，但本机 Rosetta 可运行；在临时主程序副本上成功为两个 slice 同时追加 load command 108，原 WeChatTweak load command 107 保持不变。
- 临时注入后的主程序仍为 x86_64/arm64 universal，重新 ad-hoc 签名并验证通过。
- 正式备份目录为 `/Users/zp/zptmp/WeChatTweak-backups/wechat-3.8.8-28585-20260817-1238`；包含原 `WeChat`、完整 `WeChatTweak.framework`、`Info.plist` 和注入后的 `WeChat.patched`。
- 正式 App 的两个 Mach-O slice 均新增 `@executable_path/libWeChatTweakVoiceFix.dylib`，旧 framework load command 保持在前。
- App 深度严格签名验证通过；重新启动后进程稳定，同时映射旧 framework 和新 dylib。
- 统一日志出现 `[WeChatTweakVoiceFix] Voice recall hooks installed`，证明三个旧 hook 已被兼容补丁成功替换。
- 历史已撤回语音的原始 server ID 已被旧插件覆盖，无法仅靠本补丁自动反推；修复针对之后新发生的撤回。

## 技术决策
| 决策 | 理由 |
|------|------|
| 保留原始 `mesSvrID` | 播放、下载和转文字均依赖原消息身份或其派生资源索引 |
| 撤回状态独立存储 | 避免继续复用业务身份字段表达 UI 状态 |
| 优先复用微信已有 `MMRevokeMsgService`/DB（若 3.8.8 API 稳定） | 已有持久化和按 server ID 查询能力，且旧源码曾使用过该方案 |
| 若内部 DB API 不安全，则退回插件自有 NSUserDefaults 有界集合 | 降低私有 API 变更和数据损坏风险 |
| 在独立旧版源码工作区构建 | 避免把已删除的完整 1.x Xcode 项目混入当前 2.x 分支 |
| 使用 `MMRevokeMsgService` 保存原始 server ID 的撤回记录 | 复用微信已有持久化，并让播放/转文字继续看到不变的消息身份 |
| 提示拦截和 cell 标记都查询撤回 DB | 完全移除 `mesSvrID == mesLocalID` 这一破坏性标记约定 |
| 兼容补丁直接替换旧 framework 已交换后的三个 IMP | 无需 JRSwizzle/CocoaPods，且能继续调用微信原始实现处理自己撤回和 cell 渲染 |
| IMP 替换前用 `dladdr` 确认当前实现来自旧 framework | 防止在旧 hook 尚未完成或版本不匹配时误替换微信原始方法 |
| 100ms 重试、最多 100 次 | 给旧 framework 初始化留出时间，同时在不兼容版本上有限失败 |

## 遇到的问题
| 问题 | 解决方案 |
|------|---------|
| `revokemsg.db` 不是普通 SQLite | 不直接操作，使用微信运行时服务 API 或插件自有存储 |
| 旧代码不在当前工作树 | 从 1.5.0 发布提交建立独立 worktree |
| 当前无全局 CocoaPods | 尝试 `bundle exec pod install`，失败时再采用锁定版本的隔离安装 |
| CocoaPods 两种下载路径均卡住 | 停止完整 framework 构建，部署无依赖 runtime 兼容 dylib；保留源码修复供网络恢复后整包构建 |

## 资源
- 本地旧源码提交：tag `1.5.0` / `724c2177105d0dce227c947a554cc77a7c6eec5a`。
- 已安装 framework：`/Applications/微信.app/Contents/MacOS/WeChatTweak.framework`。
- 上游实现：`WeChatTweak/AntiRevoke.m`。
- 修复 worktree：`/Users/zp/GIT/WeChatTweak-3.8.8-voice-fix`，分支 `fix/3.8.8-voice-recall`。
- 构建产物：`.build/voice-recall-fix/libWeChatTweakVoiceFix.dylib`。
- 临时注入验证目录：`/tmp/wct-voice-fix.QJPHFq`（保留，未自动删除）。
- 正式安装位置：`/Applications/微信.app/Contents/MacOS/libWeChatTweakVoiceFix.dylib`。

## 视觉/浏览器发现
- GitHub issue #713：文字、图片、表情可拦截，语音显示拦截但不能播放。
- GitHub issue #768：再次报告语音防撤回不能播放。
- GitHub issue #809：报告多个 macOS 和微信版本都有相同问题。

---
*每执行2次查看/浏览器/搜索操作后更新此文件*
*防止视觉信息丢失*

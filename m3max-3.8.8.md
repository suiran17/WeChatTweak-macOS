# WeChat 3.8.8（M3 Max）适配说明

## 说明

1. 本版本基于原版 WeChatTweak 1.5.0（适配微信 3.3.3）继续迭代，用于支持 Mac 微信 3.8.8 的消息防撤回。
2. 当前验证环境为 Apple M3 Max，微信 3.8.8（Build 28585）。微信主程序和 WeChatTweak 均为 `x86_64 + arm64` 通用二进制。
3. 本次重点修复语音消息撤回后仍保留在会话中，但无法播放、无法转译文字的问题。
4. 操作系统 macos 15

## 问题现象

旧版防撤回逻辑可以阻止微信删除语音文件和聊天记录，但对方撤回语音后会出现：

- 语音消息仍显示在聊天窗口中；
- 本地语音文件没有被删除；
- 点击语音无法正常播放；
- “转文字”功能无法正常使用。

因此，问题不是语音文件被删除，而是语音消息的身份信息被防撤回逻辑修改后，微信无法继续关联原有语音资源。

## 根因

原版 `AntiRevoke.m` 在拦截他人消息撤回时执行了类似以下逻辑：

```objc
messageData.mesSvrID = messageData.mesLocalID;
```

并通过 `mesSvrID == mesLocalID` 判断消息是否已经撤回。

`mesSvrID` 不只是防撤回标记，还参与微信对消息及其语音资源的识别。修改该字段后，虽然消息记录和语音文件仍然存在，但播放和语音转文字所需的关联关系被破坏。

## 修复方案

修复遵循以下原则：

- 不再修改 `mesSvrID`；
- 保留原始消息 ID 和全部语音元数据；
- 使用微信自身的 `MMRevokeMsgService`、`MMRevokeMsgDB` 和 `RevokeMsgItem` 独立记录撤回状态；
- 消息界面的“已撤回”标记改为查询独立撤回记录，不再比较 `mesSvrID` 和 `mesLocalID`；
- 自己发送的消息仍沿用微信原始撤回流程。

### 长期源码修复

源码修复位于独立工作树：

- 分支：`fix/3.8.8-voice-recall`
- 工作树：`/Users/zp/GIT/WeChatTweak-3.8.8-voice-fix`
- 核心修改：`WeChatTweak/AntiRevoke.m`
- 头文件补充：`WeChatTweak/Supporting Files/WeChatTweakHeaders.h`

### 当前安装方式

原版 1.5.0 工程依赖 CocoaPods，当前环境未能完整取得旧版本依赖，因此本次先构建了一个无第三方依赖的兼容补丁：

```text
/Applications/微信.app/Contents/MacOS/libWeChatTweakVoiceFix.dylib
```

该补丁会等待原 WeChatTweak 完成加载，确认目标方法来自 `WeChatTweak.framework` 后，再替换撤回处理和界面标记相关实现。如果运行环境不匹配，补丁会停止安装 Hook，不直接改动未知实现。

补丁源码和构建脚本位于：

- `VoiceRecallFix/VoiceRecallFix.m`
- `scripts/build-voice-recall-fix.sh`

## 已完成的验证

| 检查项 | 结果 |
| --- | --- |
| 补丁二进制架构 | `x86_64 + arm64` |
| 编译警告检查 | 使用 `-Wall -Wextra -Werror`，通过 |
| 补丁签名检查 | 通过 |
| 微信 App 深度签名检查 | 通过 |
| 微信进程加载原 WeChatTweak | 已确认 |
| 微信进程加载语音修复补丁 | 已确认 |
| Hook 运行日志 | `Voice recall hooks installed` |
| 修复源码修改 `mesSvrID` 检查 | 未发现赋值 |

以上是安装和运行时验证。真实语音撤回链路仍需使用另一个微信账号进行业务验收，不能仅凭 Hook 加载成功判定功能完全正常。

## 业务验收步骤

- [ ] 使用另一个账号发送一条新的语音消息；
- [ ] 撤回前确认语音可以播放；
- [ ] 撤回前确认语音可以转译文字；
- [ ] 由发送方撤回该语音；
- [ ] 确认接收方会话中仍保留该语音；
- [ ] 确认撤回后仍可以播放；
- [ ] 确认撤回后仍可以转译文字；
- [ ] 确认界面显示撤回标记；
- [ ] 补充测试文字、图片撤回，确认原有功能没有回归。

## 备份与恢复

安装前备份目录：

```text
/Users/zp/zptmp/WeChatTweak-backups/wechat-3.8.8-28585-20260817-1238
```

备份内容包括原微信主程序、原 `WeChatTweak.framework`、`Info.plist` 和注入补丁后的主程序副本。

关键文件 SHA-256：

| 文件 | SHA-256 |
| --- | --- |
| 原微信主程序 `WeChat` | `5e52d49f8581237e0f3b4ae87b8f70d76401e956e518f7a306b5cb729cf34433` |
| 原 WeChatTweak 二进制 | `ccedc93ac1af17c29f0f25deaf34368aacb1d54a1527b1a97ce866595d0e89fb` |
| 当前微信主程序 | `1cb2027a91c33f8f098a619440d8ea33f2b84665dacfe19a490b3105d7337d5b` |
| 当前语音修复补丁 | `8bb900503c7d01871fdd8f9dc8a3851129b3a6e3a33e781dc735f8a9c641b241` |

如需回退，先完全退出微信，再执行：

```bash
ditto \
  /Users/zp/zptmp/WeChatTweak-backups/wechat-3.8.8-28585-20260817-1238/WeChat \
  /Applications/微信.app/Contents/MacOS/WeChat

ditto \
  /Users/zp/zptmp/WeChatTweak-backups/wechat-3.8.8-28585-20260817-1238/WeChatTweak.framework \
  /Applications/微信.app/Contents/MacOS/WeChatTweak.framework

codesign --force --deep --sign - /Applications/微信.app
codesign --verify --deep --strict --verbose=4 /Applications/微信.app
open /Applications/微信.app
```

恢复原主程序后，即使补丁文件仍保留在 `MacOS` 目录中也不会被加载；确认回退正常后可再手动移走该文件。

## 已知限制

1. 本次补丁只针对微信 3.8.8（Build 28585）验证。微信升级后需要重新检查方法签名和运行时行为。
2. 微信重新安装或升级可能覆盖主程序中的补丁加载项，需要重新适配和安装。
3. 修复只保证新发生的撤回不再破坏 `mesSvrID`。历史上已经被旧逻辑改写 ID 的语音，无法仅凭本补丁自动恢复原服务端消息 ID。
4. 当前仍需完成上述真实账号语音撤回验收，再确认最终业务效果。

## 其他

本次安装没有替换原 `WeChatTweak.framework`，只在现有框架之外增加兼容补丁，并修改微信主程序使其加载该补丁。

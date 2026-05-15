# App — AI Remote WeChat Mini Program (Flutter)

通过手机 App 与 AI 对话来远程开发微信小程序的工具。

## 功能

- AI 对话开发：通过聊天与 AI 协作开发小程序
- 实时预览：右滑查看小程序 UI 截图
- 远程点击：在截图上点击模拟操作
- 会话回退：输入 `/undo` 查看历史并回退
- 多会话管理：切换/继续历史对话
- 支持 Claude (Claude Code) 和 OpenAI

## 运行

```bash
flutter run
```

## 配置

首次使用需在设置页填写：
- Backend URL（默认 http://localhost:3000）
- API Key
- AI 提供商 / 模型

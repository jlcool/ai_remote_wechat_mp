# Backend — AI Remote WeChat Mini Program

## 前置条件

- Node.js >= 18
- 本机安装 [Claude Code](https://docs.anthropic.com/claude-code) 或 `openai` CLI
- 微信开发者工具（若使用 automator 功能）

## 配置

编辑 `config.json`：

```json
{
  "apiKey": "your-secret-key",
  "projectPath": "/path/to/wechat-miniprogram",
  "automatorPort": 9420,
  "connectDevtools": true,
  "aiProvider": "claude",
  "aiModel": "claude-opus-4-7"
}
```

## 运行

```bash
npm run dev
```

默认监听 `http://localhost:3000`。通过 `PORT` 环境变量修改端口。

## API

所有接口需 `Authorization: Bearer <api-key>` 请求头。

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | /health | 健康检查 |
| GET | /screenshot | 获取小程序截图（base64） |
| POST | /click | 远程点击 `{ x, y }`（0~1 比例坐标） |
| POST | /chat | AI 对话 `{ message, conversationId? }` |
| GET | /conversations | 会话列表 |
| GET | /conversations/:id | 会话详情 |
| GET | /conversations/:id/turns | 各轮摘要 |
| POST | /history/rollback | 回退 `{ conversationId, targetTurnId }` |

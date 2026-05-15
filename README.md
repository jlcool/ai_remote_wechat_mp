# AI Remote WeChat Mini Program

通过手机 App 与 AI 对话，远程控制开发机上的微信小程序——让 AI 读写代码、截图预览、远程点击，并支持对话级别的代码回退。

---

## 整体架构

```
┌─────────────────────┐        HTTP/REST        ┌──────────────────────────────────┐
│   App (Flutter)     │ ◄────────────────────► │   Backend (TypeScript / Node.js) │
│                     │                         │                                  │
│  · AI 对话界面       │                         │  · AI 接口代理 (Claude / OpenAI)  │
│  · 小程序 UI 预览    │                         │  · 文件读写工具                   │
│  · 历史回退          │                         │  · miniprogram-automator 控制    │
│  · 设置页            │                         │  · 截图 / 远程点击                │
└─────────────────────┘                         │  · 代码快照 / 回退                │
                                                └──────────────┬───────────────────┘
                                                               │ automator API
                                                ┌──────────────▼───────────────────┐
                                                │   微信开发者工具（本机运行）        │
                                                │   miniprogram-automator          │
                                                └──────────────────────────────────┘
```

手机 App 通过 **Cloudflare Tunnel** 公网域名访问运行在开发机上的 Backend，无需公网 IP 或开放防火墙端口。

---

## 目录结构

```
ai_remote_wechat_mp/
├── backend/          # Node.js + TypeScript 后端服务
├── app/              # Flutter 移动端 App
└── README.md
```

---

## 快速开始

### 1. 启动 Backend

```bash
cd backend
npm install
```

编辑 `backend/config.json`：

```json
{
  "apiKey": "your-secret-key",
  "projectPath": "/path/to/your/miniprogram",
  "automatorPort": 9420,
  "connectDevtools": true,
  "aiProvider": "claude",
  "aiModel": "claude-opus-4-7",
  "openaiApiKey": ""
}
```

启动服务（默认监听 `localhost:3000`）：

```bash
npm run dev
```

### 2. 启动 Cloudflare Tunnel

将本机 `localhost:3000` 映射到公网域名，供手机 App 访问。

**前置条件**：
- 安装 [cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/)
- 域名 DNS 已托管到 Cloudflare
- 已完成隧道创建和域名绑定（见下方「Cloudflare Tunnel 配置说明」）

启动隧道：

```bash
cloudflared tunnel run
```

或指定配置文件：

```bash
cloudflared tunnel --config ~/.cloudflared/config.yml run
```

成功后，`https://ai-wechat.zhizao8.com` 即可访问本机 `localhost:3000`。

### 3. 配置 App

打开 App → 设置页，填入：

| 设置项 | 值 |
|--------|-----|
| Backend URL | `https://ai-wechat.zhizao8.com` |
| API Key | 与 `config.json` 中 `apiKey` 一致 |

---

## Cloudflare Tunnel 配置说明

### 原理

```
手机 App → Cloudflare 边缘节点 → cloudflared 客户端（开发机）→ localhost:3000
```

`cloudflared` 在开发机上主动向 Cloudflare 建立出站长连接，Cloudflare 将公网请求反向代理进来。**无需公网 IP，无需开放任何入站端口。**

### 配置文件

位于 `~/.cloudflared/config.yml`：

```yaml
tunnel: <tunnel-id>
credentials-file: ~/.cloudflared/<tunnel-id>.json
ingress:
  - hostname: ai-wechat.zhizao8.com
    service: http://localhost:3000
  - service: http_status:404
```

### 首次配置步骤

```bash
# 1. 安装 cloudflared（macOS）
brew install cloudflare/cloudflare/cloudflared

# 2. 登录 Cloudflare 账号
cloudflared tunnel login

# 3. 创建隧道
cloudflared tunnel create ai-wechat

# 4. 绑定域名（自动在 Cloudflare DNS 添加 CNAME 记录）
cloudflared tunnel route dns ai-wechat ai-wechat.zhizao8.com

# 5. 编辑 ~/.cloudflared/config.yml（填入上方配置内容）

# 6. 启动
cloudflared tunnel run
```

### 设为开机自启（可选）

```bash
sudo cloudflared service install
sudo launchctl start com.cloudflare.cloudflared
```

### 验证是否生效

```bash
curl https://ai-wechat.zhizao8.com/health
```

返回 `{"status":"ok"}` 表示隧道和后端均正常运行。

---

## Backend API

所有接口需携带请求头：`Authorization: Bearer <apiKey>`

| 方法 | 路径 | 说明 |
|------|------|------|
| `POST` | `/chat` | 发送对话消息，AI 自动调用工具并返回回复 |
| `GET` | `/screenshot` | 获取当前小程序截图（base64） |
| `POST` | `/click` | 远程点击 `{ x, y }`（比例坐标 0~1） |
| `POST` | `/history/rollback` | 回退到指定对话轮次 |
| `GET` | `/conversations` | 获取所有会话列表 |
| `GET` | `/conversations/:id` | 获取指定会话的完整消息记录 |
| `GET` | `/health` | 健康检查 |

---

## AI 工具能力

Backend 向 AI 暴露以下工具，AI 可在对话中自动调用：

| 工具 | 说明 |
|------|------|
| `read_file` | 读取小程序项目内的文件 |
| `write_file` | 写入文件 |
| `list_files` | 列出目录结构 |
| `take_screenshot` | 截图当前小程序界面 |
| `click_element` | 点击指定坐标 |
| `navigate_to` | 跳转到指定页面 |
| `git_undo` | 撤销上一次 AI 提交（git reset --hard HEAD~1） |

---

## 代码回退机制

每轮 AI 对话完成文件修改后，Backend 自动执行 `git commit` 记录快照。回退时执行 `git reset --hard` 到目标轮次，会话历史同步截断。

```
POST /history/rollback
{ "conversationId": "xxx", "targetTurnId": "yyy" }
```

---

## 技术栈

| 模块 | 技术 |
|------|------|
| Backend | Node.js + TypeScript + Express |
| AI 调用 | Claude (tool use) / OpenAI (function calling) |
| 小程序控制 | miniprogram-automator |
| 公网穿透 | Cloudflare Tunnel |
| App | Flutter (iOS / Android) |
| 状态管理 | GetX |

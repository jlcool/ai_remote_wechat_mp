# AI Remote WeChat Mini Program 开发工具 — 实现计划

## 项目概述

一个允许开发者通过手机 App 与 AI 对话来远程开发微信小程序的工具。AI 运行在后端机器（开发机）上，能够读写小程序代码、通过 miniprogram-automator 截图预览、远程点击，并支持对话级别的代码回退。

---

## 整体架构

```
┌─────────────────────┐        HTTP/REST        ┌──────────────────────────────────┐
│   App (Flutter)     │ ◄────────────────────► │   Backend (TypeScript)           │
│                     │                         │                                  │
│  ·  AI 对话界面      │                         │  ·  AI 接口代理 (Claude/OpenAI)   │
│  ·  小程序 UI 预览   │                         │  ·  文件读写工具                  │
│  ·  历史回退         │                         │  ·  miniprogram-automator 控制   │
│  ·  设置页           │                         │  ·  截图 / 远程点击               │
└─────────────────────┘                         │  ·  代码快照 / 回退               │
                                                └──────────────┬───────────────────┘
                                                               │ automator API
                                                ┌──────────────▼───────────────────┐
                                                │   微信开发者工具 (本机运行)        │
                                                │   miniprogram-automator          │
                                                └──────────────────────────────────┘
```

---

## 一、Backend (TypeScript)

### 技术栈

- **Runtime**: Node.js + TypeScript
- **框架**: Express.js
- **AI 调用**: 子进程调用系统安装的 `claude -p`（Claude Code CLI）、`openai` CLI
- **小程序控制**: `miniprogram-automator`
- **其他**: `fs-extra`、`git`（代码快照）

### 目录结构

```
backend/
├── src/
│   ├── index.ts              # 入口，Express 启动
│   ├── middleware/
│   │   └── auth.ts           # API Key 鉴权中间件
│   ├── routes/
│   │   ├── chat.ts           # POST /chat — 发送消息，AI 响应
│   │   ├── screenshot.ts     # GET  /screenshot — 获取当前截图
│   │   ├── click.ts          # POST /click — 远程点击
│   │   ├── history.ts        # POST /history/rollback — 回退到指定轮次
│   │   └── conversations.ts  # GET /conversations, GET /conversations/:id
│   ├── ai/
│   │   ├── index.ts          # AI provider 统一接口
│   │   ├── claude.ts         # Claude 实现（tool use）
│   │   └── openai.ts         # OpenAI 实现（function calling）
│   ├── tools/                # AI 可调用的工具
│   │   ├── readFile.ts
│   │   ├── writeFile.ts
│   │   ├── listFiles.ts
│   │   ├── screenshot.ts
│   │   └── click.ts
│   ├── automator/
│   │   └── index.ts          # miniprogram-automator 封装
│   ├── db/
│   │   └── index.ts          # 会话持久化（JSON 文件，存 data/ 目录）
│   └── config.ts             # 读取配置（项目路径、端口等）
├── data/                     # 运行时数据目录（.gitignore）
│   └── conversations/        # 每个会话一个 JSON 文件
├── config.json               # 运行时配置文件
├── package.json
└── tsconfig.json
```

### 核心流程：AI 对话

```
POST /chat  { message, conversationId? }
  │
  ├─ 1. 追加用户消息到会话历史
  ├─ 2. 调用 AI（携带工具定义）
  ├─ 3. AI 循环调用工具（read_file / write_file / screenshot / click）
  ├─ 4. 工具执行结果返回给 AI，直到 AI 给出最终文本回复
  ├─ 5. AI 完成后，对小程序项目执行 git add -A && git commit（记录 commitSha）
  ├─ 6. 将 commitSha 存入本轮会话记录
  └─ 7. 返回 { reply, screenshotBase64?, turnId, commitSha }
```

### 代码回退方案

依赖小程序项目的 git 历史。每轮 AI 完成文件修改后自动 commit，回退时 `git reset --hard` 到目标轮次的 commit，同时截断会话历史。若项目尚未初始化 git，backend 启动时自动 `git init`。

```
POST /history/rollback  { conversationId, targetTurnId }
  ├─ git reset --hard <targetTurnId 对应的 commitSha>
  └─ 截断会话历史到 targetTurnId
```

AI 工具中也暴露 `git_undo` 工具，允许 AI 自身在对话中主动调用回退（对应 Claude Code 的 `/undo` 语义）。

### AI 工具定义（AI 可调用）

| 工具名 | 描述 | 参数 |
|--------|------|------|
| `read_file` | 读取项目内文件 | `path` |
| `write_file` | 写入项目内文件 | `path`, `content` |
| `list_files` | 列出目录下文件 | `dir` |
| `take_screenshot` | 截图当前小程序界面 | — |
| `click_element` | 点击指定坐标 | `x`, `y` |
| `navigate_to` | 跳转到指定页面 | `pagePath` |
| `git_undo` | 撤销上一次 git commit（git reset --hard HEAD~1） | — |

### REST API 设计

```
POST   /chat                     发送对话消息，返回 AI 回复 + 可选截图
GET    /screenshot               获取最新小程序截图（base64）
POST   /click                    远程点击 { x, y }（坐标为截图比例值 0~1）
POST   /history/rollback         回退 { conversationId, targetTurnId }
GET    /conversations            获取所有会话列表（id、标题、更新时间）
GET    /conversations/:id        获取指定会话的完整消息记录
GET    /conversations/:id/turns  获取各轮摘要（turnId、用户消息摘要、时间、commitSha）
GET    /health                   健康检查
```

所有接口均需 `Authorization: Bearer <api-key>` 请求头。

### config.json 结构

```json
{
  "apiKey": "your-secret-key",
  "projectPath": "/path/to/miniprogram",
  "automatorPort": 9420,
  "connectDevtools": true,
  "aiProvider": "claude",
  "aiModel": "claude-opus-4-7",
  "openaiApiKey": ""
}
```

---

## 二、App (Flutter)

### 技术栈

- Flutter（iOS + Android）
- 状态管理: `get`（GetX）
- HTTP: `dio`
- 本地存储: `shared_preferences`（仅存设置：backend URL、API Key、AI 配置）
- 图片处理: `photo_view`（截图缩放/点击）
- 对话历史存服务端，App 重装后从 backend 拉取，无需本地持久化

### 页面结构

```
app/
└── lib/
    ├── main.dart
    ├── pages/
    │   ├── chat_page.dart         # 主页：AI 对话（默认视图）
    │   ├── preview_page.dart      # 小程序 UI 预览
    │   └── settings_page.dart     # 设置页
    ├── widgets/
    │   ├── message_bubble.dart    # 消息气泡（文本 + 截图）
    │   ├── preview_panel.dart     # 截图预览面板（支持点击）
    │   └── history_list.dart      # 历史对话列表（支持回退）
    ├── models/
    │   ├── message.dart
    │   └── settings.dart
    ├── services/
    │   └── backend_service.dart   # 与 backend 通信
    └── controllers/
        ├── chat_controller.dart      # GetX：对话状态、消息列表、发送/回退
        └── settings_controller.dart  # GetX：设置读写
```

### 主页面布局（横向滑动）

```
┌────────────────────────────────────┐
│  < 预览区（截图）  │  对话区（默认） >│
│                                    │
│  向左滑：预览    向右回：对话        │
└────────────────────────────────────┘
```

使用 `PageView` 实现两页横向切换：
- **Page 0（左）**：小程序 UI 截图（全屏，支持点击发送远程 click）
- **Page 1（右）**：AI 对话主界面（默认展示此页）

对话页顶部有历史记录图标，可展开下拉列表查看历史轮次。输入框支持斜杠命令（`/` 触发提示）。

### 截图点击逻辑

1. 截图以 `Image.memory(base64Decode(...))` 展示在 `GestureDetector` 上
2. 用户点击后，计算点击位置相对于图片显示区域的比例 `(x/w, y/h)`
3. 将比例坐标 `POST /click { x: 0.3, y: 0.7 }` 发送给 backend
4. Backend 将比例坐标乘以截图实际分辨率，调用 automator 点击

### 会话历史（服务端存储）

- App 启动后调用 `GET /conversations` 拉取历史会话列表
- 进入某个会话调用 `GET /conversations/:id` 拉取完整消息记录
- 消息记录渲染到对话列表，截图作为消息附件展示
- 重装 App 后只需重新配置 backend URL 和 API Key，历史即恢复

### 斜杠命令

输入框检测到以 `/` 开头时弹出命令提示浮层，回车执行（不发给 AI）：

| 命令 | 说明 |
|------|------|
| `/undo` | 展示最近对话历史，点击某条回退到该轮次 |

**`/undo` 执行流程：**

```
用户输入 /undo 并发送
  │
  ├─ 1. App 调用 GET /conversations/:id/turns（返回最近 N 轮摘要）
  ├─ 2. 对话列表末尾插入一条特殊"历史选择卡片"消息
  │      卡片内容：每轮显示「用户消息摘要 + 时间」，可滚动
  ├─ 3. 用户点击某一轮
  │      ├─ App 调用 POST /history/rollback { conversationId, targetTurnId }
  │      ├─ Backend: git reset --hard <该轮 commitSha>，截断会话记录
  │      └─ App: 移除该轮及之后的消息 + 移除历史选择卡片，UI 更新
  └─ 用户点击取消 / 发送新消息 → 关闭卡片，不执行回退
```

**历史选择卡片示例：**
```
┌─────────────────────────────────┐
│ 选择要回退到的位置：              │
│                                 │
│ ○  修改首页背景色         14:32 │
│ ○  添加底部导航栏         14:20 │
│ ○  创建商品列表页面       13:58 │
│                        [取消]   │
└─────────────────────────────────┘
```

### 设置项

| 设置项 | 说明 | 默认值 |
|--------|------|--------|
| Backend URL | 后端服务地址 | `http://localhost:3000` |
| API Key | 后端鉴权密钥 | — |
| AI 提供商 | Claude / OpenAI | Claude |
| AI 模型 | 模型 ID | `claude-opus-4-7` |

> 项目路径、automator 端口、是否连接开发者工具这三项存在 `backend/config.json`，通过 backend 机器本地修改，不从 app 端下发（避免 app 控制服务器文件系统路径的安全问题）。  
> 如有需要，可后续在 backend 增加 `GET/POST /config` 接口让 app 也能配置这些项。

---

## 三、实现阶段

### Phase 1 — Backend 基础框架
- [x] 初始化 TypeScript 项目，配置 Express
- [x] API Key 鉴权中间件
- [x] config.json 读取
- [x] miniprogram-automator 封装（连接、截图、点击）
- [x] `GET /screenshot` 和 `POST /click` 接口
- [x] 启动时检测项目目录是否有 git，没有则 `git init`

### Phase 2 — AI 对话核心
- [x] 工具定义（read_file、write_file、list_files、screenshot、click、git_undo）
- [x] Claude 实现（tool use 循环）
- [x] OpenAI 实现（function calling 循环）
- [x] 会话持久化（data/conversations/ JSON 文件）
- [x] `POST /chat` 接口（含每轮结束后 git commit）
- [x] `GET /conversations`、`GET /conversations/:id` 接口
- [x] `POST /history/rollback` 接口（git reset + 截断会话记录）

### Phase 3 — App 基础功能
- [x] GetX 初始化（SettingsController、ChatController）
- [x] 设置页（shared_preferences 存 backend URL、API Key、AI 配置）
- [x] `BackendService` HTTP 客户端
- [x] 启动时从 `GET /conversations` 拉取历史会话列表
- [x] 基础对话界面（发送消息、展示 AI 回复）
- [x] 消息中展示截图

### Phase 4 — App 高级功能
- [x] PageView 横向滑动切换预览/对话
- [x] 预览页截图点击 → 远程 click
- [x] 斜杠命令解析（`/undo`）+ 输入框提示浮层
- [x] 历史选择卡片组件（展示轮次摘要、点击触发回退、取消关闭）
- [x] 会话切换（从服务端加载历史会话）

### Phase 5 — 收尾
- [x] 错误处理 & 加载状态
- [x] Backend README（部署说明）
- [x] App README

---

## 待确认 / 后续可扩展

- Backend 是否需要支持同时多个 conversationId（多会话）？当前方案支持，但 app 端先做单会话。
- 截图分辨率映射：automator 返回的截图尺寸需与小程序模拟器分辨率一致，点击坐标才准确。
- AI 流式输出（SSE）：当前方案等 AI 完成后一次性返回，后续可改为流式提升体验。

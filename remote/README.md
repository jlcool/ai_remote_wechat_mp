# Remote Control Server

macOS 屏幕远程控制服务端，通过 WebSocket 向 App 推送实时截图，并接受点击/滑动指令。

## 依赖

```bash
cd remote
pip install -r requirements.txt
```

> macOS 需要在「系统设置 → 隐私与安全 → 辅助功能」和「屏幕录制」中授权 Terminal / Python。

## 启动

```bash
python server.py
```

启动后弹出全屏截图界面，**拖拽选择控制区域**后松手，服务端开始运行。

- WebSocket 端口：**8765**
- 帧率：~15fps，JPEG quality 65

## App 配置

在 App「设置」页的 **Remote URL** 填写：

```
ws://<服务端IP>:8765
```

## 协议（客户端 → 服务端）

| 消息 | 说明 |
|------|------|
| `{"type":"click","x":0.5,"y":0.5}` | 点击（相对选区的归一化坐标） |
| `{"type":"swipe","x1":0.2,"y1":0.8,"x2":0.2,"y2":0.2}` | 滑动 |
| `{"type":"select_region"}` | 重新选区 |
| `{"type":"ping"}` | 心跳 |

## 协议（服务端 → 客户端）

| 消息 | 说明 |
|------|------|
| `{"type":"screenshot","data":"<base64 JPEG>"}` | 实时帧 |
| `{"type":"region","region":[x1,y1,x2,y2]}` | 当前选区（逻辑像素） |
| `{"type":"pong"}` | 心跳响应 |

## 重新选区

- 在 App 预览页点击右上角 **「选区」** 按钮
- 或在服务端控制台重启 `python server.py`（自动加载上次选区，按 n 重选）

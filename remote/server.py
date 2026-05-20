#!/usr/bin/env python3
"""
远程控制 + AI 服务端（纯 WebSocket）
端口 8765 处理所有功能：
  推送：screenshot / region
  请求：chat / get_conversations / get_conversation / get_turns / rollback
  控制：click / swipe / select_region / ping
"""

import asyncio
import json
import os
import socket
import subprocess

import pyautogui
from PIL import Image, ImageGrab, ImageTk
import tkinter as tk
from websockets.asyncio.server import serve as ws_serve

import capture
import db as _db
import ai_runner

WS_PORT     = 8765
CONFIG_PATH = os.path.join(os.path.dirname(__file__), "config.json")

_clients:           set = set()
_streaming_clients: set = set()   # 仅向这些客户端推流（已打开预览页）
_cfg:               dict = {}


# ─── 配置 ─────────────────────────────────────────────────────────────────────

def load_config() -> dict:
    if not os.path.exists(CONFIG_PATH):
        return {}
    try:
        with open(CONFIG_PATH, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def save_config(cfg: dict) -> None:
    try:
        with open(CONFIG_PATH, "w", encoding="utf-8") as f:
            json.dump(cfg, f, ensure_ascii=False, indent=2)
    except Exception:
        pass


# ─── 显示缩放检测 ──────────────────────────────────────────────────────────────

def detect_scale() -> None:
    try:
        root = tk.Tk()
        logical_w = root.winfo_screenwidth()
        root.destroy()
        img = ImageGrab.grab()
        capture.set_scale(img.width / logical_w if logical_w else 1.0)
    except Exception:
        capture.set_scale(1.0)
    print(f"显示缩放: {capture._scale:.1f}x")


# ─── 区域选择 UI ───────────────────────────────────────────────────────────────

def _mac_raise_above_dock(root, screen_w: int, screen_h: int) -> None:
    """把 Tkinter 窗口提升到 NSScreenSaverWindowLevel，覆盖 Dock 和 Menu Bar。"""
    try:
        from AppKit import NSApplication, NSScreen, NSScreenSaverWindowLevel
        root.update()  # 确保 NSWindow 句柄已创建
        app  = NSApplication.sharedApplication()
        # app.windows() 包含所有窗口（含无标题栏窗口）
        # 用屏幕全尺寸匹配我们的 overrideredirect 窗口
        full_w = NSScreen.mainScreen().frame().size.width
        full_h = NSScreen.mainScreen().frame().size.height
        for win in app.windows():
            fw = win.frame().size.width
            fh = win.frame().size.height
            # 宽度匹配逻辑屏宽即可（高度因坐标系差异可能有偏差）
            if abs(fw - full_w) < 5:
                win.setLevel_(NSScreenSaverWindowLevel)
                win.makeKeyAndOrderFront_(None)
                print(f"[window level] 已提升至 NSScreenSaverWindowLevel ({fw:.0f}×{fh:.0f})")
                return
        print("[window level] 未找到匹配窗口，Dock/Menu Bar 可能无法遮挡")
    except Exception as e:
        print(f"[window level] 无法提升窗口级别: {e}")


def select_region_ui() -> tuple | None:
    _tmp = tk.Tk()
    screen_w = _tmp.winfo_screenwidth()
    screen_h = _tmp.winfo_screenheight()
    _tmp.destroy()

    # 先截图（窗口弹出前），避免自身出现在背景里
    screenshot = None
    try:
        screenshot = ImageGrab.grab()
        # 截屏返回黑色说明屏幕录制权限未授权
        pixels = [screenshot.getpixel((
            int(screenshot.width  * x),
            int(screenshot.height * y),
        ))[:3] for x, y in [(0.25,0.25),(0.5,0.5),(0.75,0.75)]]
        if all(r <= 10 and g <= 10 and b <= 10 for r, g, b in pixels):
            screenshot = None
    except Exception:
        screenshot = None

    root = tk.Tk()
    root.overrideredirect(True)          # 无标题栏、无关闭按钮
    root.attributes("-topmost", True)
    root.geometry(f"{screen_w}x{screen_h}+0+0")
    root.configure(bg="#000000")

    canvas = tk.Canvas(root, bg="#000000", cursor="crosshair", highlightthickness=0)
    canvas.pack(fill=tk.BOTH, expand=True)

    photo = None
    if screenshot:
        try:
            display_img = screenshot.resize(
                (screen_w, screen_h), Image.Resampling.LANCZOS
            )
            photo = ImageTk.PhotoImage(display_img)
            canvas.create_image(0, 0, anchor="nw", image=photo)
        except Exception:
            screenshot = None

    if not screenshot:
        canvas.create_text(
            screen_w // 2, screen_h // 2,
            text="⚠  截图权限未授权\n请在系统设置→隐私与安全性→屏幕录制中授权 Terminal",
            fill="#FFCC00", font=("Arial", 15), justify="center",
        )

    # ── 注意：不用 stipple 做初始遮罩 ──────────────────────────────────────────
    # Tkinter canvas 的 stipple 透明区域显示的是画布背景色（#000000），
    # 而非下层图片，因此 fill+stipple+黑底 = 全黑，会完全盖住截图。
    # 初始状态直接显示截图，拖拽时再用不透明矩形压暗选区外部。

    # 四块压暗矩形（选区外部）和一个选区边框——预先创建，拖拽时原地更新坐标
    # 初始坐标全为 0,0,0,0（不可见）
    _DIM  = dict(fill="#000000", outline="")
    dim0  = canvas.create_rectangle(0, 0, 0, 0, **_DIM)   # 上
    dim1  = canvas.create_rectangle(0, 0, 0, 0, **_DIM)   # 下
    dim2  = canvas.create_rectangle(0, 0, 0, 0, **_DIM)   # 左
    dim3  = canvas.create_rectangle(0, 0, 0, 0, **_DIM)   # 右
    sel_r = canvas.create_rectangle(0, 0, 0, 0, outline="#FF3B30", width=2)

    # 顶部提示文字（始终在最上层）
    canvas.create_rectangle(
        screen_w // 2 - 240, 14, screen_w // 2 + 240, 46,
        fill="#1C1C1E", outline="", tags="hint",
    )
    hint_id = canvas.create_text(
        screen_w // 2, 30,
        text="拖拽选择要控制的屏幕区域  |  松手确认  |  ESC 取消",
        fill="white", font=("Arial", 13), tags="hint",
    )

    start  = [0, 0]
    result = [None]

    def _close():
        root.withdraw()
        root.after(80, root.destroy)

    def on_press(e):
        start[0], start[1] = e.x, e.y

    def on_drag(e):
        x1, y1 = min(start[0], e.x), min(start[1], e.y)
        x2, y2 = max(start[0], e.x), max(start[1], e.y)
        # 原地更新四块压暗矩形坐标（避免 create/delete 闪烁）
        canvas.coords(dim0, 0,  0,  screen_w, y1)
        canvas.coords(dim1, 0,  y2, screen_w, screen_h)
        canvas.coords(dim2, 0,  y1, x1,       y2)
        canvas.coords(dim3, x2, y1, screen_w, y2)
        canvas.coords(sel_r, x1, y1, x2, y2)
        canvas.itemconfig(hint_id,
            text=f"选区 {x2-x1} × {y2-y1}  |  松手确认  |  ESC 取消")
        canvas.tag_raise("hint")

    def on_release(e):
        x1, y1 = min(start[0], e.x), min(start[1], e.y)
        x2, y2 = max(start[0], e.x), max(start[1], e.y)
        if x2 - x1 > 20 and y2 - y1 > 20:
            result[0] = (x1, y1, x2, y2)
        _close()

    canvas.bind("<ButtonPress-1>",   on_press)
    canvas.bind("<B1-Motion>",       on_drag)
    canvas.bind("<ButtonRelease-1>", on_release)
    root.bind("<Escape>", lambda _: _close())

    # 提升到系统 Dock/Menu Bar 之上
    root.lift()
    root.focus_force()
    _mac_raise_above_dock(root, screen_w, screen_h)

    root.mainloop()
    return result[0]


# ─── 截图捕获 ──────────────────────────────────────────────────────────────────

async def capture_frame() -> str | None:
    loop = asyncio.get_event_loop()
    try:
        return await loop.run_in_executor(None, capture.grab_frame)
    except Exception as e:
        print(f"  [截图] 捕获异常: {type(e).__name__}: {e}")
        return None


# ─── WebSocket 推流 ────────────────────────────────────────────────────────────

async def stream_to(ws) -> None:
    addr = getattr(ws, "remote_address", "?")
    frame_count = none_count = 0
    print(f"  [推流] 就绪 → {addr}")
    while ws in _clients:
        # 只向已开启预览的客户端推流
        if ws not in _streaming_clients:
            await asyncio.sleep(0.3)
            continue
        frame = await capture_frame()
        if frame is None:
            none_count += 1
            if none_count <= 3 or none_count % 30 == 0:
                print(f"  [推流] None 第{none_count}次")
            await asyncio.sleep(0.5)
            continue
        none_count = 0
        try:
            await ws.send(json.dumps({"type": "screenshot", "data": frame}))
            frame_count += 1
            if frame_count == 1:
                print(f"  [推流] ✓ 首帧 {len(frame)*3//4//1024} KB → {addr}")
            elif frame_count % 150 == 0:
                print(f"  [推流] {frame_count} 帧 → {addr}")
        except Exception as e:
            print(f"  [推流] 发送失败: {e}")
            break
        await asyncio.sleep(1 / 15)
    print(f"  [推流] 结束，共 {frame_count} 帧")


async def broadcast(msg: dict) -> None:
    if not _clients:
        return
    data = json.dumps(msg)
    await asyncio.gather(*[c.send(data) for c in _clients], return_exceptions=True)


# ─── 请求处理（带 reqId，各自独立 task）──────────────────────────────────────────

async def _send_ok(ws, req_id: str, payload: dict) -> None:
    await ws.send(json.dumps({"reqId": req_id, **payload}))


async def _send_err(ws, req_id: str, message: str) -> None:
    await ws.send(json.dumps({"type": "error", "reqId": req_id, "message": message}))


async def handle_chat(ws, msg: dict) -> None:
    req_id = msg.get("reqId", "")
    user_message = msg.get("message", "")
    if not user_message:
        await _send_err(ws, req_id, "message is required")
        return

    conv_id = msg.get("conversationId")
    conv = _db.get_conversation(conv_id) if conv_id else None
    if conv is None:
        conv = _db.create_conversation()

    new_session = msg.get("newSession", False)
    session_id = None if new_session else conv.get("claudeSessionId")
    history = []
    for t in conv.get("turns", []):
        history.append({"role": "user",      "content": t["userMessage"]})
        history.append({"role": "assistant",  "content": t["aiReply"]})

    print(f"[chat] conv={conv['id']} session={session_id or 'none'}")

    async def _push_chunk(delta: str) -> None:
        try:
            await ws.send(json.dumps({
                "type":  "chat_chunk",
                "reqId": req_id,
                "delta": delta,
            }))
        except Exception as e:
            print(f"[chat] push chunk failed: {e}")

    try:
        result = await ai_runner.run_ai(
            history, user_message, _cfg, session_id, on_chunk=_push_chunk,
        )
    except Exception as e:
        await _send_err(ws, req_id, str(e))
        return

    if result.get("claudeSessionId"):
        _db.set_claude_session_id(conv["id"], result["claudeSessionId"])

    screenshot_b64 = capture.grab_frame()

    # git 自动提交
    commit_sha = None
    project_path = _cfg.get("projectPath", "")
    if project_path:
        try:
            status = subprocess.run(
                ["git", "status", "--porcelain"],
                cwd=project_path, capture_output=True, text=True, timeout=5,
            )
            if status.stdout.strip():
                subprocess.run(["git", "add", "-A"], cwd=project_path, timeout=10)
                out = subprocess.run(
                    ["git", "commit", "-m", f"AI turn: {user_message[:60]}"],
                    cwd=project_path, capture_output=True, text=True, timeout=15,
                )
                for line in out.stdout.splitlines():
                    if "]" in line:
                        part = line.split("]")[0].split()[-1]
                        if len(part) >= 7:
                            commit_sha = part
                        break
        except Exception as e:
            print(f"[git] skipped: {e}")

    turn = _db.append_turn(
        conv["id"], user_message, result["reply"],
        screenshot_b64=screenshot_b64, commit_sha=commit_sha,
    )
    await _send_ok(ws, req_id, {
        "type":             "chat_result",
        "conversationId":   conv["id"],
        "turnId":           turn["turnId"],
        "reply":            result["reply"],
        "screenshotBase64": screenshot_b64,
        "commitSha":        commit_sha,
    })


async def handle_get_conversations(ws, msg: dict) -> None:
    req_id = msg.get("reqId", "")
    offset = int(msg.get("offset") or 0)
    raw_limit = msg.get("limit")
    limit = int(raw_limit) if raw_limit is not None else None
    page = _db.list_conversations(offset=offset, limit=limit)
    await _send_ok(ws, req_id, {
        "type":    "conversations",
        "data":    page["items"],
        "total":   page["total"],
        "hasMore": page["hasMore"],
        "offset":  offset,
    })


async def handle_get_conversation(ws, msg: dict) -> None:
    req_id = msg.get("reqId", "")
    conv = _db.get_conversation(msg.get("conversationId", ""))
    if conv is None:
        await _send_err(ws, req_id, "Conversation not found")
        return
    await _send_ok(ws, req_id, {"type": "conversation", "data": conv})


async def handle_get_turns(ws, msg: dict) -> None:
    req_id = msg.get("reqId", "")
    data = _db.get_turn_summaries(msg.get("conversationId", ""))
    await _send_ok(ws, req_id, {"type": "turns", "data": data})


async def handle_rollback(ws, msg: dict) -> None:
    req_id = msg.get("reqId", "")
    conv_id = msg.get("conversationId", "")
    target_turn_id = msg.get("targetTurnId", "")

    conv = _db.get_conversation(conv_id)
    if conv is None:
        await _send_err(ws, req_id, "Conversation not found")
        return
    target = next((t for t in conv.get("turns", []) if t["turnId"] == target_turn_id), None)
    if target is None:
        await _send_err(ws, req_id, "Turn not found")
        return

    commit_sha = target.get("commitSha")
    project_path = _cfg.get("projectPath", "")
    if commit_sha and project_path:
        try:
            subprocess.run(
                ["git", "reset", "--hard", commit_sha],
                cwd=project_path, check=True, timeout=15,
            )
        except Exception as e:
            await _send_err(ws, req_id, f"git reset failed: {e}")
            return

    _db.truncate_after_turn(conv_id, target_turn_id)
    await _send_ok(ws, req_id, {"type": "rollback_result", "ok": True, "targetTurnId": target_turn_id})


async def handle_select_region() -> None:
    loop = asyncio.get_event_loop()
    region = await loop.run_in_executor(None, select_region_ui)
    if region:
        capture.set_region(region)
        _cfg["region"] = list(region)
        save_config(_cfg)
        print(f"新区域: {region}")
        await broadcast({"type": "region", "region": list(region)})


# ─── 消息分发 ──────────────────────────────────────────────────────────────────

_HANDLERS = {
    "chat":              handle_chat,
    "get_conversations": handle_get_conversations,
    "get_conversation":  handle_get_conversation,
    "get_turns":         handle_get_turns,
    "rollback":          handle_rollback,
}

async def handle_message(ws, raw: str) -> None:
    try:
        msg = json.loads(raw)
    except Exception:
        return

    t = msg.get("type")
    region = capture._region

    # ── 有 reqId 的请求 ────────────────────────────
    if t in _HANDLERS:
        await _HANDLERS[t](ws, msg)
        return

    # ── 无需应答的控制指令 ──────────────────────────
    if t == "click":
        if region:
            x1, y1, x2, y2 = region
            cx = x1 + msg["x"] * (x2 - x1)
            cy = y1 + msg["y"] * (y2 - y1)
            loop = asyncio.get_event_loop()
            await loop.run_in_executor(None, lambda: pyautogui.click(cx, cy))

    elif t == "swipe":
        if region:
            x1, y1, x2, y2 = region
            w, h = x2 - x1, y2 - y1
            sx = x1 + msg["x1"] * w
            sy = y1 + msg["y1"] * h
            dy = (msg["y2"] - msg["y1"]) * h
            dx = (msg["x2"] - msg["x1"]) * w
            # 转换为滚轮点击数：负 dy（上划）→ 正（向上滚）
            v_clicks = max(-25, min(25, int(-dy / 25)))
            h_clicks = max(-25, min(25, int(-dx / 25)))
            loop = asyncio.get_event_loop()

            def do_scroll():
                pyautogui.moveTo(sx, sy)
                if v_clicks:
                    pyautogui.scroll(v_clicks, x=sx, y=sy)
                if h_clicks:
                    pyautogui.hscroll(h_clicks, x=sx, y=sy)

            await loop.run_in_executor(None, do_scroll)

    elif t == "set_streaming":
        if msg.get("active"):
            _streaming_clients.add(ws)
            print(f"  [推流] 开启 → {getattr(ws, 'remote_address', '?')}")
        else:
            _streaming_clients.discard(ws)
            print(f"  [推流] 暂停 → {getattr(ws, 'remote_address', '?')}")

    elif t == "select_region":
        await handle_select_region()

    elif t == "ping":
        req_id = msg.get("reqId")
        pong = {"type": "pong"}
        if req_id:
            pong["reqId"] = req_id
        await ws.send(json.dumps(pong))


# ─── 连接入口 ──────────────────────────────────────────────────────────────────

async def handler(ws) -> None:
    addr = getattr(ws, "remote_address", "?")
    print(f"[连接] {addr}  在线: {len(_clients)+1}")
    _clients.add(ws)
    try:
        await ws.send(json.dumps({
            "type": "region",
            "region": list(capture._region) if capture._region else None,
        }))
        stream_task = asyncio.create_task(stream_to(ws))
        try:
            async for raw in ws:
                # 每条消息独立 task，chat 等耗时操作不阻塞推流
                asyncio.create_task(handle_message(ws, raw))
        except Exception as e:
            print(f"  [异常] {addr}: {type(e).__name__}: {e}")
        finally:
            stream_task.cancel()
    finally:
        _clients.discard(ws)
        _streaming_clients.discard(ws)
        print(f"[断开] {addr}  剩余: {len(_clients)}")


# ─── 入口 ─────────────────────────────────────────────────────────────────────

async def main() -> None:
    global _cfg
    pyautogui.FAILSAFE = False
    print("=== 远程控制 + AI 服务端 ===")

    _cfg = load_config()
    detect_scale()

    r = _cfg.get("region")
    if r and len(r) == 4:
        capture.set_region(tuple(r))

    if capture._region:
        print(f"已保存区域: {capture._region}")
        try:
            ans = input("使用已保存区域？[Y/n] ").strip().lower()
        except EOFError:
            ans = "y"
        if ans == "n":
            capture.set_region(None)

    if capture._region is None:
        print("打开区域选择界面（拖拽选区后松手）...")
        region = select_region_ui()
        if region is None:
            print("未选择区域，退出。")
            return
        capture.set_region(region)
        _cfg["region"] = list(region)
        save_config(_cfg)

    w = capture._region[2] - capture._region[0]
    h = capture._region[3] - capture._region[1]
    print(f"控制区域: {capture._region}  ({w}×{h})")

    ips = []
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None):
            ip = info[4][0]
            if ":" not in ip and not ip.startswith("127."):
                ips.append(ip)
        ips = list(dict.fromkeys(ips))
    except Exception:
        pass

    print(f"\n── WebSocket 服务 ────────────────────────────────")
    print(f"  本机:   ws://127.0.0.1:{WS_PORT}")
    for ip in ips:
        print(f"  局域网: ws://{ip}:{WS_PORT}  ← App 填这个")
    print(f"─────────────────────────────────────────────────")
    print("Ctrl+C 停止\n")

    async with ws_serve(handler, "0.0.0.0", WS_PORT) as srv:
        await srv.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n服务已停止。")

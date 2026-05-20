#!/usr/bin/env python3
"""
远程控制服务端 — 交互测试客户端

用法：
    python test_client.py [ws://127.0.0.1:8765]

连接后会持续接收截图帧，同时可在控制台输入命令：
    c 0.5 0.5          → 点击（归一化坐标，左上角为 0,0，右下角为 1,1）
    s 0.5 0.2 0.5 0.8  → 滑动（x1 y1 x2 y2）
    r                  → 发送 select_region，让服务端重新框选区域
    q                  → 退出
    <Enter>            → 显示最近一帧的尺寸信息
"""

import asyncio
import base64
import json
import sys

URL = sys.argv[1] if len(sys.argv) > 1 else "ws://127.0.0.1:8765"

# 统计
_frame_count = 0
_last_frame_size = 0


async def recv_loop(ws):
    global _frame_count, _last_frame_size
    async for raw in ws:
        msg = json.loads(raw)
        t = msg.get("type")
        if t == "screenshot":
            _frame_count += 1
            data = msg.get("data", "")
            _last_frame_size = len(base64.b64decode(data))
            # 每 30 帧打一次日志（~2 秒）
            if _frame_count % 30 == 0:
                print(f"  [帧] #{_frame_count}  大小={_last_frame_size // 1024} KB")
        elif t == "region":
            print(f"  [区域] {msg.get('region')}")
        elif t == "pong":
            print("  [pong] ✓")
        else:
            print(f"  [收到] {raw[:120]}")


async def input_loop(ws):
    loop = asyncio.get_event_loop()
    print(f"已连接 {URL}")
    print("命令: c x y | s x1 y1 x2 y2 | r | q | Enter=状态")
    print("-" * 50)
    while True:
        line = await loop.run_in_executor(None, input, "> ")
        line = line.strip()
        if not line:
            print(f"  帧数={_frame_count}  最近帧={_last_frame_size // 1024} KB")
            continue
        parts = line.split()
        cmd = parts[0].lower()

        if cmd == "q":
            print("退出")
            break

        elif cmd == "c" and len(parts) == 3:
            x, y = float(parts[1]), float(parts[2])
            await ws.send(json.dumps({"type": "click", "x": x, "y": y}))
            print(f"  → click ({x:.3f}, {y:.3f})")

        elif cmd == "s" and len(parts) == 5:
            x1, y1, x2, y2 = (float(p) for p in parts[1:])
            await ws.send(json.dumps({"type": "swipe",
                                      "x1": x1, "y1": y1, "x2": x2, "y2": y2}))
            print(f"  → swipe ({x1:.2f},{y1:.2f}) → ({x2:.2f},{y2:.2f})")

        elif cmd == "r":
            await ws.send(json.dumps({"type": "select_region"}))
            print("  → select_region 已发送，请在服务端重新框选")

        elif cmd == "ping":
            await ws.send(json.dumps({"type": "ping"}))

        else:
            print("  未知命令。c x y | s x1 y1 x2 y2 | r | q")


async def main():
    from websockets.asyncio.client import connect
    async with connect(URL) as ws:
        done, pending = await asyncio.wait(
            [
                asyncio.create_task(recv_loop(ws)),
                asyncio.create_task(input_loop(ws)),
            ],
            return_when=asyncio.FIRST_COMPLETED,
        )
        for task in pending:
            task.cancel()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n已退出")

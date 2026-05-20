"""AI 运行器 —— 对应 backend/src/ai/ 目录。"""
import asyncio
import inspect
import json
import os
import shutil
from typing import Awaitable, Callable, Optional

OnChunk = Callable[[str], Optional[Awaitable[None]]]


def _build_env() -> dict:
    extra = [
        "/usr/local/bin",
        "/opt/homebrew/bin",
        os.path.expanduser("~/.npm-global/bin"),
        os.path.expanduser("~/.local/bin"),
    ]
    path = os.pathsep.join([os.environ.get("PATH", "")] + extra)
    env: dict[str, str] = {}
    for k in ("HOME", "USER", "LOGNAME", "TMPDIR", "LANG", "LC_CTYPE", "LC_ALL"):
        if os.environ.get(k):
            env[k] = os.environ[k]
    env["PATH"] = path
    env["NO_COLOR"] = "1"
    env["TERM"] = "dumb"
    return env


def _truncate(s: str, n: int = 800) -> str:
    if s is None:
        return ""
    if len(s) <= n:
        return s
    return s[:n] + f"\n…(已截断,共 {len(s)} 字符)"


def _build_prompt(history: list[dict], user_message: str) -> str:
    if not history:
        return user_message
    lines = []
    for m in history:
        role = "User" if m["role"] == "user" else "Assistant"
        lines.append(f"{role}: {m['content']}")
    lines.append(f"User: {user_message}")
    return "\n\n".join(lines)


async def run_claude(
    history: list[dict],
    user_message: str,
    model: str,
    project_path: str,
    session_id: str | None = None,
    on_chunk: OnChunk | None = None,
) -> dict:
    claude_bin = shutil.which("claude", path=_build_env()["PATH"])
    if not claude_bin:
        raise RuntimeError("claude 命令未找到，请确认 Claude Code CLI 已安装")

    prompt = user_message if session_id else _build_prompt(history, user_message)
    args = [
        claude_bin, "-p", prompt,
        "--output-format", "stream-json",
        "--verbose",
        "--dangerously-skip-permissions",
    ]
    if model:
        args += ["--model", model]
    if session_id:
        args += ["--resume", session_id]

    print(f"[claude] spawn resume={session_id or 'none'} promptLen={len(prompt)}")

    proc = await asyncio.create_subprocess_exec(
        *args,
        cwd=project_path,
        env=_build_env(),
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )

    reply_parts: list[str] = []
    captured_session_id: str | None = None
    assistant_text_seen = False

    async def emit(text: str) -> None:
        reply_parts.append(text)
        if on_chunk is None:
            return
        try:
            res = on_chunk(text)
            if inspect.isawaitable(res):
                await res
        except Exception as e:
            print(f"[claude] on_chunk error: {e}")

    # 并发 drain stderr,避免 PIPE 满后子进程阻塞写 stderr 进而卡住 stdout
    async def _drain_stderr() -> bytes:
        chunks: list[bytes] = []
        async for ln in proc.stderr:
            chunks.append(ln)
        return b"".join(chunks)

    stderr_task = asyncio.create_task(_drain_stderr())

    async for raw_line in proc.stdout:
        line = raw_line.decode().strip()
        if not line:
            continue
        print(f"[claude stream] {line[:200]}")
        try:
            event = json.loads(line)
        except Exception:
            continue

        if not captured_session_id and event.get("session_id"):
            captured_session_id = event["session_id"]
            print(f"[claude] session_id={captured_session_id}")

        t = event.get("type")
        if t == "assistant":
            for block in event.get("message", {}).get("content", []):
                btype = block.get("type")
                if btype == "text" and block.get("text"):
                    assistant_text_seen = True
                    await emit(block["text"])
                elif btype == "tool_use":
                    name = block.get("name", "tool")
                    raw_input = block.get("input", {})
                    try:
                        inp_str = json.dumps(raw_input, ensure_ascii=False, indent=2)
                    except Exception:
                        inp_str = str(raw_input)
                    await emit(f"\n\n[工具调用] {name}\n{_truncate(inp_str)}\n")
        elif t == "user":
            for block in event.get("message", {}).get("content", []):
                if block.get("type") != "tool_result":
                    continue
                content = block.get("content", "")
                if isinstance(content, list):
                    parts: list[str] = []
                    for sub in content:
                        if isinstance(sub, dict) and sub.get("type") == "text":
                            parts.append(sub.get("text") or "")
                    text = "\n".join(p for p in parts if p)
                else:
                    text = str(content)
                tag = "[工具错误]" if block.get("is_error") else "[工具结果]"
                await emit(f"\n{tag}\n{_truncate(text)}\n")
        elif t == "result":
            # 没有任何 assistant.text 时,用 result.result 兜底一次,避免回复为空
            if not assistant_text_seen and event.get("result"):
                await emit(event["result"])
            cost = event.get("total_cost_usd")
            if cost is not None:
                print(f"[claude] cost=${float(cost):.4f}")

    stderr_data = await stderr_task
    await proc.wait()

    if proc.returncode != 0:
        stderr_text = stderr_data.decode(errors="replace")
        raise RuntimeError(stderr_text or f"claude 退出码 {proc.returncode}")

    return {
        "reply": "".join(reply_parts).strip(),
        "claudeSessionId": captured_session_id,
    }


async def run_openai(
    history: list[dict],
    user_message: str,
    model: str,
) -> dict:
    """通过系统安装的 openai CLI 调用 OpenAI。"""
    openai_bin = shutil.which("openai", path=_build_env()["PATH"])
    if not openai_bin:
        raise RuntimeError("openai CLI 未找到")

    prompt = _build_prompt(history, user_message)
    proc = await asyncio.create_subprocess_exec(
        openai_bin, "chat", "--model", model, prompt,
        env=os.environ.copy(),
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    stdout, stderr = await proc.communicate()
    if proc.returncode != 0:
        raise RuntimeError(stderr.decode() or f"openai exited {proc.returncode}")
    return {"reply": stdout.decode().strip(), "claudeSessionId": None}


async def run_ai(
    history: list[dict],
    user_message: str,
    cfg: dict,
    session_id: str | None = None,
    on_chunk: OnChunk | None = None,
) -> dict:
    provider = cfg.get("aiProvider", "claude")
    model = cfg.get("aiModel", "claude-opus-4-7")
    project_path = cfg.get("projectPath", os.getcwd())

    if provider == "openai":
        return await run_openai(history, user_message, model)
    return await run_claude(
        history, user_message, model, project_path, session_id, on_chunk=on_chunk,
    )

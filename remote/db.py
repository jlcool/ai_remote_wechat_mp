"""对话数据库 —— 与 backend/src/db/index.ts 保持相同 JSON 结构。"""
import json
import os
import uuid
from datetime import datetime, timezone
from typing import TypedDict

DATA_DIR = os.path.join(os.path.dirname(__file__), "data", "conversations")


class Turn(TypedDict, total=False):
    turnId: str
    userMessage: str
    aiReply: str
    screenshotBase64: str | None
    commitSha: str | None
    createdAt: str


class Conversation(TypedDict, total=False):
    id: str
    title: str
    turns: list[Turn]
    updatedAt: str
    claudeSessionId: str | None


def _fp(cid: str) -> str:
    return os.path.join(DATA_DIR, f"{cid}.json")


def _ensure_dir() -> None:
    os.makedirs(DATA_DIR, exist_ok=True)


def _now() -> str:
    return datetime.now(timezone.utc).isoformat()


def create_conversation() -> Conversation:
    _ensure_dir()
    conv: Conversation = {
        "id": str(uuid.uuid4()),
        "title": "新对话",
        "turns": [],
        "updatedAt": _now(),
        "claudeSessionId": None,
    }
    with open(_fp(conv["id"]), "w", encoding="utf-8") as f:
        json.dump(conv, f, ensure_ascii=False, indent=2)
    return conv


def get_conversation(cid: str) -> Conversation | None:
    fp = _fp(cid)
    if not os.path.exists(fp):
        return None
    with open(fp, encoding="utf-8") as f:
        return json.load(f)


def save_conversation(conv: Conversation) -> None:
    _ensure_dir()
    conv["updatedAt"] = _now()
    with open(_fp(conv["id"]), "w", encoding="utf-8") as f:
        json.dump(conv, f, ensure_ascii=False, indent=2)


def list_conversations(offset: int = 0, limit: int | None = None) -> dict:
    """返回 {items, total, hasMore}。limit=None 表示返回全部。"""
    _ensure_dir()
    result = []
    for fname in os.listdir(DATA_DIR):
        if not fname.endswith(".json"):
            continue
        try:
            with open(os.path.join(DATA_DIR, fname), encoding="utf-8") as f:
                conv = json.load(f)
            result.append({"id": conv["id"], "title": conv["title"], "updatedAt": conv["updatedAt"]})
        except Exception:
            pass
    result.sort(key=lambda c: c["updatedAt"], reverse=True)
    total = len(result)
    if offset < 0:
        offset = 0
    end = total if limit is None else min(total, offset + max(0, limit))
    items = result[offset:end]
    return {"items": items, "total": total, "hasMore": end < total}


def append_turn(cid: str, user_message: str, ai_reply: str,
                screenshot_b64: str | None = None,
                commit_sha: str | None = None) -> Turn:
    conv = get_conversation(cid)
    if conv is None:
        raise ValueError(f"Conversation {cid} not found")
    turn: Turn = {
        "turnId": str(uuid.uuid4()),
        "userMessage": user_message,
        "aiReply": ai_reply,
        "screenshotBase64": screenshot_b64,
        "commitSha": commit_sha,
        "createdAt": _now(),
    }
    if conv.get("title") == "新对话" and not conv.get("turns"):
        conv["title"] = user_message[:30]
    conv["turns"].append(turn)
    save_conversation(conv)
    return turn


def set_claude_session_id(cid: str, session_id: str) -> None:
    conv = get_conversation(cid)
    if conv is None:
        return
    conv["claudeSessionId"] = session_id
    save_conversation(conv)


def truncate_after_turn(cid: str, target_turn_id: str) -> None:
    conv = get_conversation(cid)
    if conv is None:
        raise ValueError(f"Conversation {cid} not found")
    turns = conv.get("turns", [])
    idx = next((i for i, t in enumerate(turns) if t["turnId"] == target_turn_id), None)
    if idx is None:
        raise ValueError(f"Turn {target_turn_id} not found")
    conv["turns"] = turns[: idx + 1]
    save_conversation(conv)


def get_turn_summaries(cid: str) -> list[dict]:
    conv = get_conversation(cid)
    if conv is None:
        return []
    return [
        {
            "turnId": t["turnId"],
            "userMessage": t["userMessage"],
            "createdAt": t["createdAt"],
            "commitSha": t.get("commitSha"),
        }
        for t in conv.get("turns", [])
    ]

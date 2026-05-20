"""共享截图状态，供 server.py 和 api.py 共同使用。"""
import base64
import io

from PIL import ImageGrab

_region: tuple | None = None
_scale: float = 1.0


def set_region(r: tuple | None) -> None:
    global _region
    _region = r


def set_scale(s: float) -> None:
    global _scale
    _scale = s


def grab_frame() -> str | None:
    """同步捕获选区，返回 JPEG base64，失败返回 None。"""
    if _region is None:
        return None
    x1, y1, x2, y2 = _region
    bbox = (
        int(x1 * _scale), int(y1 * _scale),
        int(x2 * _scale), int(y2 * _scale),
    )
    img = ImageGrab.grab(bbox=bbox).convert("RGB")
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=65)
    return base64.b64encode(buf.getvalue()).decode()

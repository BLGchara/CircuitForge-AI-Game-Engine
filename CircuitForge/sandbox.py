"""Dynamic resource isolation, path guard, payload validation, and audit logging for CircuitForge MCP."""
from __future__ import annotations

import json
import os
import re
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent
CHARA_DIR = REPO_ROOT / "chara"
SANDBOX_PRESETS_DIR = HERE / "sandbox_presets"
SANDBOX_LOGS_DIR = HERE / "sandbox_logs"
AUDIT_LOG_PATH = SANDBOX_LOGS_DIR / "mcp_audit.jsonl"

MAX_JSON_BYTES = 16384
MAX_PROMPT_CHARS = 800
MAX_SIM_TIMEOUT_SEC = 12.0
MAX_STDOUT_BYTES = 512 * 1024
MAX_AUDIT_LINES = 500

SAFE_FILENAME_RE = re.compile(r"^[A-Za-z0-9_\-\u4e00-\u9fff]{1,32}$")
ALLOWED_OPS = frozenset(
    {"trail", "fusion", "star", "ammo", "orbit", "split", "turn", "speed", "seek", "blast", "wait", "heavy"}
)


class SandboxError(ValueError):
    """Raised when a request violates CircuitForge sandbox boundaries."""


def ensure_dirs() -> None:
    SANDBOX_PRESETS_DIR.mkdir(parents=True, exist_ok=True)
    SANDBOX_LOGS_DIR.mkdir(parents=True, exist_ok=True)


def sanitize_preset_id(raw: str) -> str:
    if not isinstance(raw, str):
        raise SandboxError("预设标识必须为字符串。")
    cleaned = raw.strip()
    if not cleaned or "/" in cleaned or "\\" in cleaned or ".." in cleaned or "\x00" in cleaned:
        raise SandboxError("拒绝非法路径字符（禁止目录穿越或路径分隔符）。")
    if not SAFE_FILENAME_RE.match(cleaned):
        raise SandboxError("预设文件名仅允许 1–32 位中英文、数字、下划线或短横线。")
    return cleaned


def resolve_inside(root: Path, relative_name: str) -> Path:
    """Resolve a filename strictly inside `root`, rejecting traversal or symlink escape."""
    ensure_dirs()
    root_resolved = root.resolve()
    if "\x00" in relative_name or Path(relative_name).is_absolute():
        raise SandboxError("禁止访问沙盒外绝对路径。")
    candidate = (root_resolved / relative_name).resolve()
    try:
        candidate.relative_to(root_resolved)
    except ValueError as exc:
        raise SandboxError("路径越界：拒绝访问沙盒目录之外的文件。") from exc
    return candidate


def precheck_spec(spec: Any) -> None:
    """Fast Python-side static guard before invoking Godot's authoritative Pattern.validate()."""
    if not isinstance(spec, dict):
        raise SandboxError("模块定义必须为 JSON 对象。")
    encoded = json.dumps(spec, ensure_ascii=False).encode("utf-8")
    if len(encoded) > MAX_JSON_BYTES:
        raise SandboxError(f"模块定义超出大小上限（{MAX_JSON_BYTES} 字节）。")
    if set(spec.keys()) != {"name", "watts", "steps"}:
        raise SandboxError("顶层字段仅允许 name、watts、steps。")
    steps = spec.get("steps")
    if not isinstance(steps, list) or not (1 <= len(steps) <= 6):
        raise SandboxError("steps 必须为 1 至 6 个动作。")
    for idx, step in enumerate(steps):
        if not isinstance(step, dict):
            raise SandboxError(f"第 {idx + 1} 步动作格式非法。")
        op = step.get("op")
        if not isinstance(op, str) or op not in ALLOWED_OPS:
            raise SandboxError(f"拒绝未注册动作：{op!r}（严禁注入脚本或未知指令）。")


def sanitized_godot_env() -> dict[str, str]:
    """Strip model secrets from child engine process environment."""
    env = {
        k: v
        for k, v in os.environ.items()
        if not k.startswith("ANTHROPIC_") and not k.startswith("OPENAI_") and not k.startswith("GEMINI_")
    }
    env["FORGE_DIR"] = HERE.as_posix()
    return env


def audit_event(tool: str, status: str, duration_ms: float, detail: dict[str, Any] | None = None) -> None:
    """Append a bounded structured audit record to sandbox_logs/mcp_audit.jsonl."""
    try:
        ensure_dirs()
        record = {
            "ts": round(time.time(), 3),
            "tool": tool,
            "status": status,
            "duration_ms": round(duration_ms, 2),
            "detail": detail or {},
        }
        with AUDIT_LOG_PATH.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(record, ensure_ascii=False) + "\n")
        # Keep audit log bounded so long unattended runs never bloat disk.
        if AUDIT_LOG_PATH.stat().st_size > 256 * 1024:
            lines = AUDIT_LOG_PATH.read_text(encoding="utf-8", errors="replace").splitlines()
            AUDIT_LOG_PATH.write_text("\n".join(lines[-MAX_AUDIT_LINES:]) + "\n", encoding="utf-8")
    except OSError:
        pass

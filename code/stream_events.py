#!/usr/bin/env python3
"""Render Feynman's JSON event stream as readable live terminal output.

Reads the newline-delimited JSON that `feynman --mode json` writes on stdout and
prints the agent's thinking, tool activity, and final answer to stdout as they
arrive, so a running job shows its progress instead of only its result.
Unrecognised events are announced rather than dropped, and non-JSON lines are
passed through unchanged.
"""
import json
import sys

OUT = sys.stdout


def emit(text: str) -> None:
    OUT.write(text)
    OUT.flush()


def handle_assistant_event(event: dict) -> None:
    kind = event.get("type") or ""
    delta = event.get("delta")

    if kind == "thinking_start":
        emit("\n--- thinking ---\n")
    elif kind == "thinking_delta":
        emit(delta or "")
    elif kind == "thinking_end":
        emit("\n--- end thinking ---\n")
    elif kind == "text_start":
        emit("\n--- answer ---\n")
    elif kind == "text_delta":
        emit(delta or "")
    elif kind == "text_end":
        emit("\n")
    elif "tool" in kind:
        # Tool activity is deliberately silent: only thinking and answer print.
        pass
    elif isinstance(delta, str):
        emit(delta)
    else:
        emit(f"\n[event] {kind}\n")


def handle(record: dict) -> None:
    kind = record.get("type")

    if kind == "message_update":
        handle_assistant_event(record.get("assistantMessageEvent") or {})
    elif kind == "message_start":
        role = (record.get("message") or {}).get("role")
        if role and role != "system":
            emit(f"\n[{role}]\n")
    elif kind == "message_end":
        # Provider failures (no model access, quota, ...) end the message with an
        # error and no content; print it rather than finishing silently.
        message = record.get("message") or {}
        if message.get("stopReason") == "error" or message.get("errorMessage"):
            emit("\n[error] {}\n".format(message.get("errorMessage") or "model call failed"))
    elif kind == "agent_start":
        emit("\n[agent] started\n")
    elif kind == "agent_end":
        if record.get("willRetry"):
            emit("\n[agent] retrying\n")
    elif kind == "agent_settled":
        emit("\n[agent] finished{}\n".format(" (aborted)" if record.get("aborted") else ""))
    elif kind == "session":
        emit("[agent] session {}\n".format(record.get("id", "")))


def main() -> int:
    for line in sys.stdin:
        stripped = line.strip()
        if not stripped:
            continue
        try:
            record = json.loads(stripped)
        except ValueError:
            emit(line)
            continue
        if isinstance(record, dict):
            handle(record)
        else:
            emit(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())

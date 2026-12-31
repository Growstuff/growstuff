"""Claude, through the claude command and its own sign-in."""

import base64
import json

from .ai import SYSTEM, prompt_for, run_model
from .reader import Reader, Reading
from .schema import SCHEMA

MEDIA_TYPES = {b"\xff\xd8\xff": "image/jpeg", b"\x89PNG": "image/png", b"GIF8": "image/gif", b"RIFF": "image/webp"}


class ClaudeReader(Reader):
    """It has no tools, settings or MCP servers, so it can only answer."""

    default_model = "haiku"

    def read(self, packet):
        content = []
        for label, path in packet.photos:
            content += [{"type": "text", "text": f"The {label}:"}, image_block(path)]
        content.append({"type": "text", "text": prompt_for(packet)})
        command = [
            "claude", "--print", "--model", self.model, "--system-prompt", SYSTEM, "--json-schema", json.dumps(SCHEMA),
            "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--disable-slash-commands",
            "--no-session-persistence", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
        ]  # fmt: skip
        events = run_model(command, json.dumps({"type": "user", "message": {"role": "user", "content": content}}) + "\n")
        answer = next((event.get("structured_output") for event in events if event.get("type") == "result"), None)
        # The model's full name, not the short one it was asked for by.
        name = next((event["message"]["model"] for event in events if event.get("type") == "assistant"), self.model)
        return Reading(answer, name, complete=True)


def media_type(image):
    return next((kind for start, kind in MEDIA_TYPES.items() if image.startswith(start)), None)


def image_block(path):
    with open(path, "rb") as f:
        image = f.read()
    kind = media_type(image)
    if kind is None:
        raise ValueError("not a JPEG, PNG, GIF or WebP image")
    return {"type": "image", "source": {"type": "base64", "media_type": kind, "data": base64.b64encode(image).decode()}}

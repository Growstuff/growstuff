"""Any of the models GitHub Copilot offers, through the copilot command and its own sign-in."""

import json

from .ai import SYSTEM, prompt_for, run_model
from .reader import Reader, Reading
from .schema import SCHEMA


class CopilotReader(Reader):
    """It can't be held to a schema, so it is shown the schema and asked to keep to it.
    Growstuff drops anything a seed can't have."""

    default_model = "gpt-4.1"

    def read(self, packet):
        prompt = (
            f"{SYSTEM}\n\n{prompt_for(packet)}\n\nThe photos are attached, in that order. Use no tools. Answer with one JSON "
            f"object and nothing else, that fits this JSON Schema. Leave out what is not there.\n{json.dumps(SCHEMA)}"
        )
        command = [
            "copilot", "--prompt", prompt, "--model", self.model, "--output-format", "json",
            "--available-tools=ask_user", "--no-ask-user", "--disable-builtin-mcps", "--no-custom-instructions",
            "--no-remote", "--no-auto-update",
        ]  # fmt: skip
        for photo in packet.photos:
            command += ["--attachment", photo.path]
        answers = [event["data"]["content"] for event in run_model(command) if event.get("type") == "assistant.message"]
        # It sometimes wraps the object in a Markdown code block.
        answer = answers[-1] if answers else ""
        return Reading(json.loads(answer[answer.find("{") : answer.rfind("}") + 1]), self.model, complete=True)

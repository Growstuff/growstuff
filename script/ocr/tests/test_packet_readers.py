import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from packet_readers import READERS, Packet, Photo
from packet_readers.ai import prompt_for

AREA = {"place": "Wellington, New Zealand", "latitude": -41, "seasons": {"spring": [9, 10, 11], "autumn": [3, 4, 5]}}
FACTS = {"brand": "Yates", "quantity": 400}


class ReaderTest(unittest.TestCase):
    """Runs a reader with a stand-in for its command, which prints the events given."""

    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.photo = Path(scratch.name) / "front.jpg"
        self.photo.write_bytes(b"\xff\xd8\xff a photo")

    def read(self, name, events, model=None, returncode=0, stderr=""):
        printed = "\n".join(json.dumps(event) for event in events)
        done = subprocess.CompletedProcess([], returncode, stdout=printed, stderr=stderr)
        with mock.patch("subprocess.run", return_value=done) as self.command:
            return READERS[name](model).read(Packet("basil", [Photo("front", str(self.photo))]))

    def model_asked_for(self):
        command = self.command.call_args.args[0]
        return command[command.index("--model") + 1]


class CopilotReaderTest(ReaderTest):
    def answer(self, content, **options):
        return self.read("copilot", [{"type": "assistant.message", "data": {"content": content}}], **options)

    def test_reads_plain_json(self):
        self.assertEqual(self.answer(json.dumps(FACTS)).facts, FACTS)

    def test_reads_json_in_a_code_block(self):
        self.assertEqual(self.answer(f"```json\n{json.dumps(FACTS)}\n```").facts, FACTS)

    def test_refuses_an_answer_with_no_json(self):
        with self.assertRaises(ValueError):
            self.answer("I can't read this packet.")

    def test_uses_gpt_4_1_unless_told_otherwise(self):
        self.answer("{}")
        self.assertEqual(self.model_asked_for(), "gpt-4.1")

    def test_uses_the_model_it_is_told_to(self):
        self.answer("{}", model="another-model")
        self.assertEqual(self.model_asked_for(), "another-model")

    def test_says_which_model_answered(self):
        self.assertEqual(self.answer("{}", model="another-model").by, "another-model")


class ClaudeReaderTest(ReaderTest):
    EVENTS = [
        {"type": "assistant", "message": {"model": "claude-haiku-full-name"}},
        {"type": "result", "structured_output": FACTS},
    ]

    def test_reads_the_facts(self):
        self.assertEqual(self.read("claude", self.EVENTS).facts, FACTS)

    def test_uses_haiku_unless_told_otherwise(self):
        self.read("claude", self.EVENTS)
        self.assertEqual(self.model_asked_for(), "haiku")

    def test_gives_the_full_name_of_the_model(self):
        self.assertEqual(self.read("claude", self.EVENTS).by, "claude-haiku-full-name")

    def test_refuses_a_file_that_is_not_a_photo(self):
        self.photo.write_bytes(b"<html>")
        with self.assertRaisesRegex(ValueError, "not a JPEG"):
            self.read("claude", self.EVENTS)

    def test_reports_the_error_it_was_given(self):
        with self.assertRaisesRegex(RuntimeError, "limit reached"):
            self.read("claude", [{"type": "result", "is_error": True, "result": "limit reached"}])

    def test_reports_a_command_that_failed(self):
        with self.assertRaisesRegex(RuntimeError, "not signed in"):
            self.read("claude", [], returncode=1, stderr="not signed in")


class PromptTest(unittest.TestCase):
    def prompt(self, area=None):
        return prompt_for(Packet("basil", [Photo("front", "a.jpg"), Photo("back", "b.jpg")], area))

    def test_names_the_crop_and_the_sides(self):
        self.assertIn("one packet of basil seeds, the front and the back", self.prompt())

    def test_says_where_the_gardener_is(self):
        self.assertIn("near Wellington, New Zealand, at latitude -41", self.prompt(AREA))

    def test_gives_the_months_of_the_seasons_there(self):
        self.assertIn("spring is months 9, 10, 11", self.prompt(AREA))

    def test_says_when_the_place_is_not_known(self):
        self.assertIn("Where the gardener lives is not known", self.prompt())

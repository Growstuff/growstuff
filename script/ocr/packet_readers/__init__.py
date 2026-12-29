"""The ways to read a seed packet, for suggest_seed_facts.py --reader.

To add one, write a class with a read method, as reader.py describes, and list it in
READERS by the name to choose it by.
"""

from .claude import ClaudeReader
from .copilot import CopilotReader
from .reader import Packet, Photo

READERS = {"copilot": CopilotReader, "claude": ClaudeReader}

__all__ = ["READERS", "Packet", "Photo"]

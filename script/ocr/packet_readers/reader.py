"""What is given to a reader, and what it gives back."""

from abc import ABC, abstractmethod
from typing import NamedTuple


class Photo(NamedTuple):
    label: str  # front or back
    path: str  # of the downloaded file


class Packet(NamedTuple):
    crop: str
    photos: list[Photo]  # front first
    area: dict | None = None  # where to work out the sowing months for: place, latitude and seasons, if known


class Reader(ABC):
    """One way to find the facts on a packet."""

    default_model = None  # for a reader that has a choice of models

    def __init__(self, model=None):
        self.model = model or self.default_model

    @abstractmethod
    def read(self, packet):
        """The facts found, and the name of what found them, which the seed's owner is shown.

        The facts are a dict with any of the properties of SCHEMA, in schema.py. Leave out
        what was not found. Raise RuntimeError or ValueError if the packet can't be read:
        it is reported, and the next one is tried."""

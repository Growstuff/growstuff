import contextlib
import io
import json
import unittest
import urllib.error
import urllib.parse
from unittest import mock

import suggest_seed_facts
from packet_readers.reader import Reader, Reading

SERVER = "http://growstuff.example"
AREA = {"place": "Wellington, New Zealand", "latitude": -41, "seasons": {"autumn": [3, 4, 5]}}
MEMBERS = {"alice": "7", "bob": "8"}
SEEDS_OF = {"7": [2, 3, 5], "8": []}
BOTH_SIDES = [{"photo_id": "1", "label": "front", "image_url": "f.jpg"}, {"photo_id": "2", "label": "back", "image_url": "b.jpg"}]


class StandInReader(Reader):
    """Finds the facts it is given, or fails if they are an error."""

    facts = {}
    complete = True

    def read(self, packet):
        found = self.facts.get(packet.crop, {})
        if isinstance(found, Exception):
            raise found
        return Reading(dict(found), "a-reader", self.complete)


class ReadPacketTest(unittest.TestCase):
    def suggestions(self, facts, photos=BOTH_SIDES, area=AREA, complete=True):
        reader = StandInReader()
        reader.facts, reader.complete = {"basil": facts}, complete
        with mock.patch("read_packets.download", return_value="photo.jpg"):
            return suggest_seed_facts.read_packet({"seed_id": "9", "crop": "basil", "area": area}, photos, reader)

    def test_says_what_read_it(self):
        self.assertEqual(self.suggestions({})["by"], "a-reader")

    def test_puts_a_warning_before_the_comment(self):
        found = self.suggestions({"warning": "Treated.", "comment": "Two dates."})
        self.assertEqual(found["comment"], "Treated. Two dates.")

    def test_puts_a_warning_before_the_notes(self):
        found = self.suggestions({"warning": "Treated.", "description": "Full sun."})
        self.assertEqual(found["facts"]["description"], "Treated.\n\nFull sun.")

    def test_keeps_the_location_the_months_were_worked_out_for(self):
        found = self.suggestions({"sow_season": "autumn", "sow_months": [3, 4, 5]})
        self.assertEqual(found["location"], "Wellington, New Zealand")

    def test_has_no_location_when_the_packet_gives_months(self):
        self.assertEqual(self.suggestions({"sow_months": [3, 4, 5]})["location"], "")

    def test_has_no_location_when_it_is_not_known(self):
        found = self.suggestions({"sow_season": "autumn", "sow_months": [3, 4, 5]}, area=None)
        self.assertEqual(found["location"], "")

    def test_is_complete_with_both_sides(self):
        self.assertTrue(self.suggestions({})["facts_complete"])

    def test_is_not_complete_with_one_side(self):
        self.assertFalse(self.suggestions({}, photos=BOTH_SIDES[:1])["facts_complete"])

    def test_is_not_complete_when_the_reader_only_finds_some(self):
        self.assertFalse(self.suggestions({}, complete=False)["facts_complete"])

    def test_refuses_a_seed_with_no_packet_photo(self):
        with self.assertRaisesRegex(RuntimeError, "no photo labelled"):
            self.suggestions({}, photos=[])

    def test_refuses_an_answer_that_is_not_facts(self):
        reader = mock.Mock(read=mock.Mock(return_value=Reading(None, "a-reader", True)))
        with mock.patch("read_packets.download", return_value="photo.jpg"), self.assertRaisesRegex(RuntimeError, "did not answer"):
            suggest_seed_facts.read_packet({"crop": "basil", "area": None}, BOTH_SIDES, reader)


class ScriptTest(unittest.TestCase):
    """Runs the whole script against a stand-in for Growstuff, with these seeds waiting."""

    def setUp(self):
        self.crops = {number: f"crop {number}" for number in range(1, 6)}
        self.facts = {}
        self.requests = []
        self.refuse_with = None

    def script(self, *options, token="a-token"):
        environment = {"GROWSTUFF_API_TOKEN": token} if token else {}
        reader = type("AReader", (StandInReader,), {"facts": self.facts})
        out, self.errors = io.StringIO(), io.StringIO()
        with (
            mock.patch("sys.argv", ["suggest_seed_facts.py", "--base-url", SERVER, *options]),
            mock.patch.dict("os.environ", environment, clear=True),
            mock.patch.dict("suggest_seed_facts.READERS", {"copilot": reader}),
            mock.patch("urllib.request.urlopen", self.growstuff),
            contextlib.redirect_stdout(out),
            contextlib.redirect_stderr(self.errors),
        ):
            suggest_seed_facts.main()
        return [json.loads(line) for line in out.getvalue().splitlines()]

    def growstuff(self, request, timeout=None):
        self.requests.append(request)
        url = urllib.parse.urlsplit(request.full_url)
        query = dict(urllib.parse.parse_qsl(url.query))
        if request.get_method() == "PATCH":
            if self.refuse_with:
                raise urllib.error.HTTPError(request.full_url, self.refuse_with, "Refused", {}, None)
            return io.BytesIO(b"{}")
        if url.path.endswith(".jpg"):
            return io.BytesIO(b"a photo")
        if url.path == "/api/v1/photos":
            return self.page([self.photo(1, "back"), self.photo(2, "front"), self.photo(3, None)])
        if url.path == "/api/v1/members":
            return self.page([{"id": number} for slug, number in MEMBERS.items() if slug == query["filter[slug]"]])
        if url.path == "/api/v1/seeds":
            size, number = int(query["page[size]"]), int(query["page[number]"])
            waiting = SEEDS_OF.get(query.get("filter[owner_id]"), list(self.crops))
            return self.page([self.seed(seed) for seed in waiting[size * (number - 1) : size * number]])
        return self.page(self.seed(int(url.path.rsplit("/", 1)[1])))

    def page(self, data):
        crops = [{"type": "crops", "id": str(number), "attributes": {"name": name}} for number, name in self.crops.items()]
        return io.BytesIO(json.dumps({"data": data, "included": crops}).encode())

    def seed(self, number):
        crop = {"data": {"type": "crops", "id": str(number)}}
        return {"id": str(number), "attributes": {}, "relationships": {"crop": crop}}

    def photo(self, number, label):
        return {"id": str(number), "attributes": {"label": label, "fullsize-url": f"{SERVER}/{number}.jpg"}}

    def saved(self):
        return [request for request in self.requests if request.get_method() == "PATCH"]

    def test_reads_every_seed_waiting(self):
        self.assertEqual([seed["seed_id"] for seed in self.script()], ["1", "2", "3", "4", "5"])

    def test_reads_on_past_the_first_page(self):
        with mock.patch("read_packets.PAGE_SIZE", 2):
            self.assertEqual(len(self.script()), 5)

    def test_stops_at_the_limit(self):
        self.assertEqual([seed["seed_id"] for seed in self.script("--limit", "2")], ["1", "2"])

    def test_stops_at_a_limit_partway_through_a_page(self):
        with mock.patch("read_packets.PAGE_SIZE", 2):
            self.assertEqual(len(self.script("--limit", "3")), 3)

    def test_reads_only_the_seeds_named(self):
        self.assertEqual([seed["seed_id"] for seed in self.script("--seed", "4", "2")], ["4", "2"])

    def test_reads_only_the_packets_of_the_member_named(self):
        self.assertEqual([seed["seed_id"] for seed in self.script("--member", "alice")], ["2", "3", "5"])

    def test_reads_all_the_pages_of_a_member(self):
        with mock.patch("read_packets.PAGE_SIZE", 2):
            self.assertEqual(len(self.script("--member", "alice")), 3)

    def test_leaves_out_a_members_packets_already_read(self):
        self.script("--member", "alice")
        listed = [request.full_url for request in self.requests if "/api/v1/seeds?" in request.full_url]
        self.assertIn(urllib.parse.urlencode({"filter[needs_suggestions]": "true"}), listed[0])

    def test_reads_nothing_for_a_member_with_none_waiting(self):
        self.assertEqual(self.script("--member", "bob"), [])

    def test_stops_when_there_is_no_such_member(self):
        with self.assertRaisesRegex(SystemExit, "no member called carol"):
            self.script("--member", "carol")

    def test_takes_seeds_or_a_member_but_not_both(self):
        with self.assertRaises(SystemExit):
            self.script("--seed", "4", "--member", "alice")

    def test_reads_the_front_first_and_only_packet_photos(self):
        self.assertEqual(self.script("--limit", "1")[0]["sides"], ["front", "back"])

    def test_saves_nothing_unless_told_to(self):
        self.script()
        self.assertEqual(self.saved(), [])

    def test_saves_what_was_read(self):
        self.facts["crop 1"] = {"brand": "Yates"}
        self.script("--limit", "1", "--upload")
        attributes = json.loads(self.saved()[0].data)["data"]["attributes"]
        self.assertEqual(attributes["suggestions"]["facts"]["brand"], "Yates")

    def test_saves_to_the_seed_that_was_read(self):
        self.script("--seed", "4", "--upload")
        self.assertEqual(self.saved()[0].full_url, f"{SERVER}/api/v1/seeds/4")

    def test_needs_a_token_to_save(self):
        with self.assertRaisesRegex(SystemExit, "needs GROWSTUFF_API_TOKEN"):
            self.script("--upload", token=None)

    def test_goes_on_after_a_packet_it_cannot_read(self):
        self.facts["crop 1"] = RuntimeError("too blurred")
        self.script("--limit", "2", "--upload")
        self.assertEqual([request.full_url for request in self.saved()], [f"{SERVER}/api/v1/seeds/2"])

    def test_says_why_a_packet_was_not_read(self):
        self.facts["crop 1"] = RuntimeError("too blurred")
        self.assertEqual(self.script("--limit", "1")[0]["action"], "not read: too blurred")

    def test_goes_on_after_a_seed_it_cannot_save(self):
        self.refuse_with = 422
        self.assertEqual([seed["action"] for seed in self.script("--limit", "2", "--upload")], ["not saved: HTTP 422"] * 2)

    def test_stops_when_the_token_is_refused(self):
        self.refuse_with = 403
        with self.assertRaisesRegex(SystemExit, "is the token an admin's"):
            self.script("--upload")

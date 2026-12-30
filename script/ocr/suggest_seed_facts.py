#!/usr/bin/env python3
"""Work out the facts of a seed from the photos of its packet, and suggest them to its owner.

Asks a Growstuff server's API for the seeds with a photo of the packet that has not
been read for suggestions yet, or that was added since only part of the packet could
be. For each it shows a model all of the packet's photos,
front and back together, and asks for the facts printed there: brand, barcode, row
spacing and so on, notes of anything else useful, and a comment if the packet has a
safety warning or contradicts itself. With --upload they go on the seed as suggestions,
and CropBot tells its owner, who chooses which to save. Nothing on the seed itself is
changed.

What reads the packets is chosen with --reader: copilot, which uses GPT-4.1, or claude,
which uses Haiku. Each can be given another of its models with --model. They run the
command of the same name, with its own sign-in. packet_readers says how to add another.

    script/ocr/suggest_seed_facts.py --limit 5
    script/ocr/suggest_seed_facts.py --seed 1234 1235
    script/ocr/suggest_seed_facts.py --member alice
    script/ocr/suggest_seed_facts.py --limit 5 --reader claude --model sonnet
    GROWSTUFF_API_TOKEN=... script/ocr/suggest_seed_facts.py --limit 5 --upload

One JSON object per seed goes to stdout, progress and errors to stderr.

    GROWSTUFF_URL        the server (default https://www.growstuff.org)
    GROWSTUFF_API_TOKEN  the API token of an admin (Settings > Apps), for --upload, and to
                         work out when to sow where the owner lives

Needs only the python3 standard library, and the copilot or claude command, signed in.
"""

import argparse
import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request

import read_packets as packets
from packet_readers import READERS, Packet, Photo


def packet_photos(base_url, token, seed_id):
    """The newest photo of each side of a seed's packet, front first."""
    query = urllib.parse.urlencode({"filter[seed_id]": seed_id, "page[size]": packets.PAGE_SIZE})
    sides = {}
    for photo in packets.get_json(f"{base_url}/api/v1/photos?{query}", token)["data"]:  # oldest first
        label = photo["attributes"]["label"]
        if label:
            sides[label] = {"photo_id": photo["id"], "label": label, "image_url": photo["attributes"]["fullsize-url"]}
    return [sides[label] for label in sorted(sides, reverse=True)]


def get_seeds(url, token):
    page = packets.get_json(url, token)
    crops = {crop["id"]: crop["attributes"]["name"] for crop in page.get("included", []) if crop["type"] == "crops"}
    seeds = page["data"] if isinstance(page["data"], list) else [page["data"]]
    return [
        {
            "seed_id": seed["id"],
            "crop": crops[seed["relationships"]["crop"]["data"]["id"]],
            "area": seed["attributes"].get("owner-area"),  # only shown to an admin, and nothing if they haven't said
        }
        for seed in seeds
    ]


def member_id(base_url, token, slug):
    query = urllib.parse.urlencode({"filter[slug]": slug})
    members = packets.get_json(f"{base_url}/api/v1/members?{query}", token)["data"]
    if not members:
        sys.exit(f"There is no member called {slug}.")
    return members[0]["id"]


def seeds_to_read(base_url, token, args):
    """The seeds asked for, or all those waiting, of one member or of everyone. The whole list
    is fetched first, as those suggested for partway through would drop off it and shift the
    pages not yet asked for."""
    if args.seed:
        urls = [f"{base_url}/api/v1/seeds/{number}?include=crop" for number in args.seed]
        return [seed for url in urls for seed in get_seeds(url, token)][: args.limit]
    filters = {"filter[needs_suggestions]": "true"}
    if args.member:
        filters["filter[owner_id]"] = member_id(base_url, token, args.member)
    found = []
    size = min(args.limit or packets.PAGE_SIZE, packets.PAGE_SIZE)
    for page in range(1, 10_000):
        query = urllib.parse.urlencode(filters | {"include": "crop", "page[size]": size, "page[number]": page})
        more = get_seeds(f"{base_url}/api/v1/seeds?{query}", token)
        found += more
        if len(more) < size or (args.limit and len(found) >= args.limit):
            break
    return found[: args.limit]


def read_packet(seed, photos, reader):
    """What the reader finds on a packet, as the suggestions Growstuff keeps."""
    if not photos:
        raise RuntimeError("it has no photo labelled as the front or back of the packet")
    with tempfile.TemporaryDirectory() as scratch:
        files = []
        for photo in photos:
            path = packets.download(photo["image_url"], scratch, f"photo-{photo['photo_id']}")
            if path is None:
                raise RuntimeError(f"could not download photo {photo['photo_id']}")
            files.append(Photo(photo["label"], path))
        facts, read_by, complete = reader.read(Packet(seed["crop"], files, seed["area"]))
    if not isinstance(facts, dict):
        raise RuntimeError("the reader did not answer with facts")
    # A warning is for the owner to see now, and to keep.
    warning = facts.pop("warning", "")
    comment = " ".join(filter(None, [warning, facts.pop("comment", "")]))
    facts["description"] = "\n\n".join(filter(None, [warning, facts.get("description")]))
    # Where the months were worked out for, if they depend on it. Growstuff keeps that, and not the season itself.
    location = seed["area"]["place"] if seed["area"] and facts.get("sow_season") and facts.get("sow_months") else ""
    # Whether there is nothing more to find: a side with no photo could have more on it.
    facts_complete = complete and {photo["label"] for photo in photos} == {"front", "back"}
    return {"comment": comment, "facts": facts, "facts_complete": facts_complete, "location": location, "by": read_by}


def save_suggestions(base_url, token, seed_id, suggestions):
    attributes = {"suggestions": suggestions}
    body = {"data": {"type": "seeds", "id": seed_id, "attributes": attributes}}
    request = urllib.request.Request(
        f"{base_url}/api/v1/seeds/{seed_id}", data=json.dumps(body).encode(), method="PATCH"
    )
    request.add_header("Content-Type", packets.JSON_API)
    request.add_header("Accept", packets.JSON_API)
    request.add_header("Authorization", f"Bearer {token}")
    urllib.request.urlopen(request, timeout=60).close()


def run(base_url, token, args):
    reader = READERS[args.reader](args.model)
    waiting = seeds_to_read(base_url, token, args)
    saved = 0
    for count, seed in enumerate(waiting, 1):
        print(f"Reading the packet of seed {seed['seed_id']} ({count} of {len(waiting)})", file=sys.stderr)
        photos = packet_photos(base_url, token, seed["seed_id"])
        result = seed | {"sides": [photo["label"] for photo in photos]}
        try:
            suggestions = read_packet(seed, photos, reader)
            result |= suggestions
            result["action"] = "would suggest"
            if args.upload:
                save_suggestions(base_url, token, seed["seed_id"], suggestions)
                result["action"] = "suggested"
                saved += 1
        except FileNotFoundError as error:
            sys.exit(f"The {error.filename} command was not found, or could not be started.")
        except urllib.error.HTTPError as error:
            if error.code in (401, 403):
                sys.exit(f"The server refused to save (HTTP {error.code}): is the token an admin's?")
            result["action"] = f"not saved: HTTP {error.code}"
        except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
            result["action"] = f"not read: {error}"
        print(json.dumps(result, ensure_ascii=False), flush=True)
    outcome = f"{saved} suggested" if args.upload else "nothing saved without --upload"
    print(f"{len(waiting)} packet(s) done, {outcome}.", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--base-url", default=os.environ.get("GROWSTUFF_URL", packets.DEFAULT_URL))
    parser.add_argument("--limit", "-n", type=int, help="read only the first N packets (the oldest)")
    which = parser.add_mutually_exclusive_group()
    which.add_argument("--seed", nargs="+", type=int, metavar="ID", help="read these seeds' packets, even if read before")
    which.add_argument("--member", metavar="NAME", help="read only this member's packets: the name in their profile's address")
    parser.add_argument("--upload", action="store_true", help="save the suggestions, and tell the seeds' owners")
    parser.add_argument("--reader", choices=READERS, default="copilot", help="what reads the packets (default copilot)")
    parser.add_argument("--model", help="the reader's model: copilot has gpt-4.1 (default) and others, claude has haiku (default), sonnet and opus")
    args = parser.parse_args()

    if args.limit is not None and args.limit < 1:
        sys.exit("--limit must be at least 1.")
    token = os.environ.get("GROWSTUFF_API_TOKEN")
    if args.upload and not token:
        sys.exit("--upload needs GROWSTUFF_API_TOKEN: the API token of an admin (Settings > Apps).")

    base_url = args.base_url.rstrip("/")
    print(f"Server: {base_url}", file=sys.stderr)
    try:
        run(base_url, token, args)
    except urllib.error.HTTPError as error:
        sys.exit(f"The server said {error.code} {error.reason} for {error.url}")
    except (urllib.error.URLError, TimeoutError) as error:
        sys.exit(f"Could not reach {base_url}: {getattr(error, 'reason', error)}")


if __name__ == "__main__":
    main()

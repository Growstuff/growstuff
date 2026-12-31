"""The facts a reader can find on a packet, as a JSON Schema that a model can be held to."""

NUMBER = {"type": "integer", "minimum": 0}


def text(description):
    return {"type": "string", "description": description}


def number(description):
    return NUMBER | {"description": description}


def one_of(values, description):
    return {"type": "string", "enum": values, "description": description}


# The fields are those of SeedSuggestions in the app, which drops any value a seed can't have.
SCHEMA = {
    "type": "object",
    "additionalProperties": False,
    "properties": {
        "variety": text("The name of the variety, without the crop's own name, in title case. Not a slogan."),
        "brand": text("The seed company, as it writes its name."),
        "barcode": text("The digits printed under the barcode, without spaces. Leave out unless every digit is readable."),
        "batch_number": text("The batch or lot number, usually stamped. Not a price code or a product number."),
        "quantity": number("How many seeds it contains, if it gives a count. Not a weight."),
        "sow_season": text(
            "When to sow, in the words the packet has for the gardener's area, such as 'spring to early autumn'. Only if it "
            "gives seasons, or differs by area, so that the months depend on where they live."
        ),
        "sow_months": {
            "type": "array",
            "items": {"type": "integer", "minimum": 1, "maximum": 12},
            "description": "The months to sow in, 1 for January, every one from the first to the last.",
        },
        "how_to_sow": text("How it says to sow: the depth, where, and thinning, in its words. A few sentences at most."),
        "germination_days_min": number("The fewest days until seedlings emerge. Weeks are 7 days."),
        "germination_days_max": number("The most days until seedlings emerge. The same as the fewest if it gives one number."),
        "days_until_maturity_min": number("The fewest days from sowing to harvest or flowering. Weeks are 7 days."),
        "days_until_maturity_max": number("The most days from sowing to harvest or flowering."),
        "row_spacing": number("Centimetres between rows. Not the space between plants."),
        "plant_before_year": number("The four-digit year of the sow by, plant before or use by date."),
        "heirloom": one_of(["heirloom", "hybrid"], "Only if it says so. F1 is a hybrid."),
        "organic": one_of(
            ["certified organic", "non-certified organic", "conventional/non-organic"],
            "Only if it says so. Certified needs a certifier's name or mark.",
        ),
        "gmo": one_of(["certified GMO-free", "non-certified GMO-free", "GMO"], "Only if it says so."),
        "hardiness": one_of(["tender", "half_hardy", "hardy"], "Only if it uses one of these words."),
        "warning": text(
            "Every safety warning on the packet, printed or stamped, in one or two short sentences, not in capitals. If the "
            "seed has been treated with something, say so and name it, as well as what not to do with the seed."
        ),
        "description": text(
            "Notes: anything else printed there that would help someone growing or storing these seeds, and that no other "
            "fact here holds, in the packet's own words, as a few short sentences. Such as the variety's history, its habit "
            "and height, sun and soil, spacing between plants, care, companion plants, harvest, uses and seasons to sow. "
            "Leave out slogans, praise, the seed company's name, addresses, websites, legal text and price codes."
        ),
        "comment": text(
            "One or two short, plain sentences to the gardener, only if the packet gives two different answers to the same "
            "thing (say both, and where each is), or part of it is hidden or blurred so that a fact can't be read. Leave it "
            "out otherwise, which is usual. A range, such as 10-15cm, is not two answers. Don't describe how things are "
            "printed, sum up the packet, or mention facts that are simply not on it."
        ),
    },
}

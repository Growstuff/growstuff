# Growstuff Wrapped: implementation brief

Mockups: https://claude.ai/artifact/3Cdto19UCgBtXG5C5BHzCP (story cards, timeline section, gardener type criteria). All numbers in the mockups are sample data.

## Goal

Two features built on one set of yearly stats:

1. **Your year in the garden**: a shareable, tap-through story of a member's year, with a public URL and share images.
2. **Friends and neighbours timeline section**: a pinned section at the top of the timeline (late December to mid January) with one card per followed member who was active this year, plus a neighbours summary.

## Decisions already made

- **Calendar year** (1 Jan to 31 Dec). A second edition will run at **Matariki** (July to June, the southern growing year), so nothing may assume a calendar year. Every summary has `edition` (`calendar-2026`, `matariki-2027`), `period_start` and `period_end`.
- The member's **name appears on every card** ("Hana's 2026 · growstuff.org") so screenshots shared out of context still say whose year it is.
- **Gardener types** use the criteria below.
- **No favourites or likes** drive anything in the story: almost nobody uses them.
- If the member uploaded photos that year, include a **photo montage** card.

## Before writing code

Check every model and column named here against the real schema (`db/schema.rb`, `app/models`). Names in this brief are guesses: `plantings.planted_at`, `harvests.harvested_at`, harvest weight and quantity, `seeds` with a parent planting, seed trades, `crops` with a perennial flag, photos, comments, follows, member location (lat/lng) and `members.created_at`. Note any that don't exist and propose the closest equivalent.

## Data model

- `YearSummary` (or `WrappedSummary`): `member_id`, `edition`, `period_start`, `period_end`, `stats` (JSON), `gardener_type`, `runner_up_type`, `generated_at`. Unique on (member, edition).
- Built by `rake wrapped:build[calendar-2026]` (Growstuff runs scheduled work as rake tasks; planned for mid December) so the story doesn't change under people. Members can rebuild after backfilling data.
- A summary is built for members who **signed in since the period began** and have **at least one planting** in it. (Changed from "at least 3 plantings or harvests".)

## Story cards (in order)

Each card is skipped when its data is missing. Every card after the cover carries the member's name ("Hana's 2026 · growstuff.org").

1. **Cover**: name, garden name, place, avatar, edition label.
2. **Big numbers**: plantings, harvests, distinct crops, total weighed harvest (kg). Supporting line: photos, seed swaps, jobs done, observations (and the most common kind), new followers.
3. **Top crop**: the crop with the most plantings plus harvests: counts, number of varieties, date it first flowered (from observations), date of first harvest, jobs done and observations for it.
4. **New this year**: crops never planted by this member before this period; also the fastest planting-to-first-harvest time.
5. **Busiest month**: 12-month chart with plantings above the axis and harvests below; month with the most harvests highlighted. Jobs done and observations per month are there too, for marks along the axis.
6. **Weather**: monthly temperature anomaly (diverging bars) and rainfall as % of the 1991–2020 normal; headline picks the most notable month. Only when the member's location is set.
7. **Rare grower**: crops grown by 5 or fewer members within 50 km this period, with avatars of the others (only members whose profiles are public).
8. **Photo montage**: only when the member uploaded at least 4 photos in the period. Lead tile = a photo of the member's top crop (latest one); the rest are spread across the months, one per month where possible, with a "+N" tile for the remainder. Caption: photo count and the most photographed crop. **Don't use favourites or likes anywhere in the story**: almost nobody uses them on Growstuff.
9. **Posts**: only when the member wrote at least 1 post in the period. Number of posts and rough word count; the post with the most comments (title, month, comment count, number of distinct commenters); two or three other post titles with months; the crop mentioned in the most posts, if crop mentions can be detected.
10. **Conversations**: only when the member gave or got at least 3 comments. Comments given and comments received (on anything commentable, check which models take comments). The top 3 members they exchanged most comments with, in both directions, showing only members with public profiles. How many different gardeners' posts they commented on.
11. **Gardener type**: type, runner-up, one evidence line, "still in the ground" plantings, Share and Save image buttons.

**Telling members**: a notification from CropBot, worded "CropBot has your 2026 garden", and a dismissable splash the next time they sign in. Both link to the story.

**Sharing**: public URL like `/members/:slug/wrapped/2026` (and `/wrapped/matariki-2027`), Open Graph image 1200×630, story image 1080×1920. Same visibility as the member's profile.

## Gardener types

Rules:
1. A member must pass a type's minimums first. Each type's score is then a percentile against every active member in the period.
2. Highest percentile wins. A tie goes to the type fewer members got this period. A runner-up is shown if it scores at the 75th percentile or above.
3. Members who joined during the period are always **The New Shoot**. Anyone who qualifies for nothing is **The Steady Gardener**.

| Type | Qualifies when | Score |
|---|---|---|
| The Experimenter | 5+ crops never planted before; those are 25%+ of this period's crops; not in first year | number of new crops |
| The Devotee | 6+ plantings; top crop is 35%+ of plantings | top crop's share |
| The Harvester | 30+ harvests; 3+ harvests per planting | harvests per planting |
| The Succession Sower | one crop planted 3+ times, each 14–42 days after the last | longest regular run |
| The Seed Saver | 5+ seed records saved from own plantings, given away or traded | saved + passed on |
| The Perennial Planner | 4+ perennial plantings; 40%+ of plantings perennial | perennial share |
| The Year-Rounder | planting or harvest in 10+ months | active months, then total records |
| The Season Sprinter | 8+ plantings; 70%+ within one 90-day window | share inside busiest 90 days |
| The Rare Grower | 3+ crops grown by 5 or fewer members within 50 km; location set | number of locally rare crops |
| The Neighbourly One | 10+ combined comments written, seed trades, new follows, posts | combined count |
| The Record Keeper | 20+ plantings and harvests; 80%+ harvests weighed or counted; most plantings dated and photographed | average completeness |
| The Organiser | 10+ jobs due this period done; 70%+ of jobs due this period done | jobs due and done |
| The Observer | 10+ observations on 3+ plantings | number of observations |
| The New Shoot | joined in this period | given, not scored |

Each type has a short positive tagline and an evidence line built from the member's numbers (see the mockup artboard).

## Friends and neighbours timeline section

- Header: "Your friends' 2026", "7 of the 9 people you follow gardened this year".
- **Who appears**: people you follow who have a summary for this edition (activity, not login), and who haven't opted out.
- **Expanded card** (first friend): plantings and harvests as dots by month, temperature against normal and rainfall % of normal on the **same month axis**, and a "You both grew…" row with one comparison ("Sam picked their first tomato 3 weeks before you").
- **Compact cards**: mini planting/harvest bars, one-line weather, one comparison line. Order by crops in common, then distance.
- **Neighbours card**: members within 30 km. Typical (median) planting date and first-harvest date for common crops compared with yours, and the most-grown crop nearby.
- Sidebar: "Your year is ready" link, and "Hide my year from friends".

## Weather

- Source: Open-Meteo historical archive (ERA5) and its climate normals (1991–2020). Free for non-commercial use, no key; confirm the terms fit Growstuff.
- Cache by grid cell (lat/lng rounded to about 0.25°), never per member. Members near each other share one lookup, and exact locations aren't revealed.
- Tables along the lines of `climate_monthlies(cell, year, month, mean_temp, precip)` and `climate_normals(cell, month, mean_temp, precip)`. Filled by a monthly job.
- Show weather only for members whose location is already public, and label it by area, not address.

## Privacy

- Story visibility follows the member's profile visibility.
- Appearing in friends' timelines is opt-out (a member setting).
- Rare-grower and neighbour cards only name members whose profiles are public; aggregates only count others.

## Suggested phases

1. `YearSummary` model, stats service and job, with specs for each stat and each type rule.
2. Story page with cards 1–5, 9, 10 and 11, public URL, share images.
3. Timeline section (without weather).
4. Climate cache and job, then the weather card and timeline weather rows.
5. Rare grower, neighbours card and photo montage.

## What the schema has (checked for phase 1)

- Plantings: `planted_at` (date, can be blank; blank goes by `created_at`). A partial transplant makes a linked planting (`source_planting_id`), counted once with its source.
- Harvests: `harvested_at`, `quantity` + `unit`, `weight_quantity` + `weight_unit`, and `si_weight` in kg.
- Seeds: `parent_planting_id` and `source = 'my own seed saving'` mark saved seed, with `saved_at`. There is no trade table: the closest are stall claims (`stalls`, `stall_seeds`, `claims`) and seeds with `source = 'traded from another person'`. Seed swaps count claims made and received.
- Crops: `perennial` exists. Varieties are child crops (`parent_id`, can nest), and plantings also have a free-text `variety`. Stats count a variety as its top-level crop.
- Photos: `created_at` and `date_taken` (Flickr). Crops link through `photo_associations.crop_id`.
- Posts: `published_at`, `subject`, `body`. Crop mentions are already detected (`crop_posts`, from `[tomato](crop)` links).
- Comments go on Post, Photo, Planting, Harvest, Seed, Observation, Job and DayUpdate (`Comment::COMMENTABLE_TYPES`).
- Follows: `follower_id`, `followed_id`, `created_at`. Members: `created_at`, `latitude`/`longitude` geocoded from the free-text `location`, `current_sign_in_at`/`last_sign_in_at`.
- There is no profile-visibility setting: every profile is public. "Public profiles only" means members who haven't been deleted.

## Open questions

- Is a member's location stored precisely enough for a 30–50 km radius, and is it public by default? *It is geocoded from whatever they typed (often a town), which is enough for 30–50 km. The location text shows on their profile.*
- Do crops have a perennial flag, or does one need adding? *Yes, `crops.perennial`.*
- Image generation for share cards: what's already in the stack, or what's acceptable to add?

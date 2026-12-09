# frozen_string_literal: true

module NeighboursHelper # rubocop:disable Metrics/ModuleLength
  include SeasonsHelper
  include HarvestsHelper

  PICTURES_SHOWN = 8
  LAUNCHED_ON = Date.new(2026, 10, 14)
  NEW_FOR = 3.months
  NEW_AFTER_VISIT = 24.hours

  # The "New" badge and welcome banner show until the member has had a day
  # with the page, or three months after launch. Someone who has never opened
  # it still sees them after that.
  def neighbours_new?
    first_seen = current_member.feature_first_seen_at(:neighbours)
    return true unless first_seen

    Time.current < first_seen + NEW_AFTER_VISIT && Time.zone.today < LAUNCHED_ON + NEW_FOR
  end

  LAYOUT_PLANTS_SHOWN = 120
  # A plant narrower than this share of the bed's width is too small to make
  # out an icon in the feed, so it is drawn as a dot.
  LAYOUT_ICON_MIN_SHARE = 0.06

  LayoutPlant = Struct.new(:x, :y, :diameter, :crop, :icon, keyword_init: true)

  # The placed plants of a garden's bed, widest first so the small ones are
  # drawn on top of the big ones, each with its crop. The crop's size is used
  # when the plant has not been resized, as on the layout page.
  def layout_plants(garden)
    placed = garden.placed_plants.includes(planting: { crop: { parent: :parent } }).limit(LAYOUT_PLANTS_SHOWN)
    plants = placed.map do |plant|
      crop = plant.planting.crop
      diameter = plant.diameter || crop.layout_diameter || 1
      LayoutPlant.new(x: plant.bed_x, y: plant.bed_y, diameter:, crop:,
                      icon: diameter >= garden.grid_columns * LAYOUT_ICON_MIN_SHARE)
    end
    plants.sort_by { |plant| -plant.diameter }
  end

  # "Today · Tue 13 Oct","Yesterday · Mon 12 Oct", then just "Sun 11 Oct".
  def day_heading(day)
    date = l(day, format: '%a %-d %b')
    today = Time.zone.today
    return t('neighbours.day.today', date:) if day == today

    day == today - 1 ? t('neighbours.day.yesterday', date:) : date
  end

  # Planned and finished jobs, which have a name of their own and no page, and animals, which have a name.
  JOB_TYPES = %w(job job_finished).freeze
  ANIMAL_TYPES = %w(animal_added animal_finished).freeze
  NAMED_TYPES = (JOB_TYPES + ANIMAL_TYPES + %w(garden_layout)).freeze
  # Things that happened to a planting, which is what they link to.
  PLANTING_ABOUT = %w(transplant observation).freeze

  GROUP_ORDER = %w(planting seed seed_trade harvest transplant planted_out planting_finished seed_finished
                   observation job_finished job garden_layout animal_added animal_finished).freeze

  # The icon that goes with each kind of thing someone did.
  def group_icon(kind)
    case kind
    when 'planting' then planting_icon
    when 'seed', 'seed_trade', 'seed_packet' then seed_icon
    when 'harvest' then harvest_icon
    when 'transplant', 'planted_out' then growing_icon
    when 'planting_finished', 'seed_finished', 'job_finished', 'animal_finished' then finished_icon
    when 'job' then icon('fas', 'calendar-days')
    when 'garden_layout' then garden_icon
    when 'animal_added' then domesticated_animal_icon
    when 'comment' then comment_icon
    when 'observation' then icon('fas', 'eye')
    end
  end

  # What someone did in a day, as [kind, garden, items]: everything they
  # planted together, everything they harvested together, and so on. Moves are
  # grouped by where they went, and "planted out" when they came from the nursery.
  def entry_groups(entry)
    entry.others.group_by { |item| group_key(item) }
      .sort_by.with_index { |((kind, _garden), _items), index| [GROUP_ORDER.index(kind), index] }
      .map { |(kind, garden), items| [kind, garden, items] }
  end

  # What someone did in a day, as [kind, sentence] lines: each group of things,
  # then each seed packet they photographed and comment they made. Other
  # photos are not here, the polaroids say that.
  def entry_lines(entry)
    groups = entry_groups(entry).map { |kind, garden, items| [kind, group_sentence(kind, garden, items)] }
    groups + packet_lines(entry) + remark_lines(entry)
  end

  # The record an entry's like button is for: the one thing they did, or the
  # photos of one thing. Nothing when the entry is about more than one thing,
  # or the one thing cannot be liked.
  def entry_likeable(entry)
    return if entry.packets.any? || entry.remarks.any?
    return if (entry.others.map(&:record) + entry.photo_subjects).uniq.size > 1

    record = (entry.others.first || entry.photos.first)&.record
    record if record.respond_to?(:liked_by?)
  end

  # "Harvested tomato and basil", "Planted out kale into The Deck".
  def group_sentence(kind, garden, items)
    things = sentence_of(group_things(items))
    t("neighbours.group.#{kind}_html", things:, count: items.size, garden: (link_to(garden.name, polymorphic_path(garden)) if garden))
  end

  SEASON_STARTS = [3, 6, 9, 12].freeze

  # The first day of the season a date is in. Both hemispheres change season
  # on the same days, so this tells us where a marker goes whichever half of
  # the world someone gardens in.
  def season_start(date)
    month = SEASON_STARTS.select { |start| start <= date.month }.max
    month ? Date.new(date.year, month, 1) : Date.new(date.year - 1, 12, 1)
  end

  # "Spring 2026", or "Spring 2026 · Autumn in the northern hemisphere" when
  # the feed has people in both halves of the world, each with its season's
  # icon. Their own hemisphere is not named, unless they have not said where
  # they live.
  def season_heading(start, neighbours)
    hemispheres = neighbours.hemispheres
    return if hemispheres.empty?

    mine = hemisphere(neighbours.member.latitude)
    names = hemispheres.each_with_index.map do |half, index|
      season = season_in(half, start)
      name = t("seasons.#{season}")
      name = "#{name} #{start.year}" if index.zero?
      unless hemispheres.one? || half == mine
        name = t('neighbours.season.in_hemisphere', season:     name,
                                                    hemisphere: t("neighbours.season.#{half}"))
      end
      safe_join([icon('fas', SeasonsHelper::SEASON_ICONS.fetch(season)), name], ' ')
    end
    safe_join(names, ' · ')
  end

  # Where someone is and when they did it: "Upper Hutt · 2 hours ago", or
  # "from 7:40am" when they did several things in a day.
  def entry_when(entry)
    times = entry.items.filter_map(&:at)
    when_text = if times.empty? then nil
                elsif entry.items.one? && entry.day == Time.zone.today then ago_in_words(times.first)
                elsif entry.items.one? then times.first.strftime('%-l:%M%P')
                else t('neighbours.day.from', time: times.min.strftime('%-l:%M%P'))
                end
    [entry.owner.location.presence, when_text].compact.join(' · ')
  end

  # Where to get the chunk of the feed after the one on the page.
  def next_feed_path(neighbours)
    if neighbours.profile?
      return member_feed_path(neighbours.member, offset: neighbours.next_offset, after: neighbours.feed.last.day.iso8601)
    end

    neighbours_feed_path(scope: neighbours.scope, offset: neighbours.next_offset, after: neighbours.feed.last.day.iso8601)
  end

  # Pictures someone took for an entry, photos first, each linking to the thing
  # it is of (the planting, rather than the photo) when there is one. Things
  # with no photo of their own are not here, whatever their crop looks like, and
  # nor are photos of seed packets, which are shown as packets. A photo is shown
  # once, whether it is in the entry as a photo or as the best photo of a thing.
  # An animal that was added with no photo stands in a drawing of its kind.
  def entry_images(entry)
    photos = entry.photos.map { |item| image_of(item.record, item.subject || item.record) }
    shown = entry.packets.map { |item| item.record.id } + entry.photos.map { |item| item.record.id }
    records = entry.others.map(&:record).select { |record| record.respond_to?(:default_photo) && record.default_photo }
    others = records.reject { |record| shown.include?(record.default_photo.id) }.map { |record| image_of(record, record) }
    (photos + others + animal_drawings(entry)).uniq { |image| image[:url] }.select { |image| image[:url] }.first(PICTURES_SHOWN)
  end

  # The drawing of its kind for each animal added in an entry that has no photo, as a picture of it.
  def animal_drawings(entry)
    animals = entry.others.select { |item| item.type == 'animal_added' }.map(&:record).reject(&:default_photo)
    animals.uniq.map { |animal| { url: animal_photo_url(animal), link: animal, caption: animal.name } }
  end

  # What is written under a photo on its polaroid, as if by hand: "carrot seed packet", "lettuce harvest", or the name
  # of the garden, job or animal. Nothing for a photo that is not of anything.
  def polaroid_caption(subject)
    case subject
    when Planting, Harvest, Seed then t("neighbours.caption.#{subject.class.name.downcase}", crop: subject.crop.name)
    when Garden, Job, DomesticatedAnimal then subject.name
    end
  end

  # The crop's photo for each crop in an entry that has a thing with no photo of
  # its own, as [{ crop:, url: }], one to a crop. These are not the gardener's
  # pictures, so they are shown apart from #entry_images.
  def entry_crop_cards(entry)
    records = entry.others.map(&:record).select { |record| record.respond_to?(:crop) && record.respond_to?(:default_photo) }
    crops = records.reject(&:default_photo).map(&:crop).uniq
    crops.filter_map { |crop| { crop:, url: crop.thumbnail_url } if crop.thumbnail_url }.first(PICTURES_SHOWN)
  end

  # What the comments under an entry need to show: those on its day, and who is writing. The day has
  # no row until someone comments, so it is asked for by its key.
  def entry_thread(entry)
    { commentableType: 'DayUpdate', commentableId: DayUpdate.key(entry.owner.id, entry.day),
      comments: entry.comments.to_a.map { |comment| comment_json(comment) },
      member: ({ name: current_member.login_name, avatar: avatar_uri(current_member, 64) } if member_signed_in?),
      labels: t('neighbours.thread') }
  end

  REMARK_EXCERPT = 140

  # "Commented on kate's tomato planting: “Lovely and sweet”", for each comment.
  def remark_lines(entry)
    entry.remarks.map do |item|
      comment = item.record
      thing = comment.commentable
      what = link_to(commented_on(thing), polymorphic_path(thing, anchor: comment_anchor(comment)))
      excerpt = truncate(Nokogiri::HTML.fragment(markdown_html(comment.body)).text.squish, length: REMARK_EXCERPT)
      ['comment', t('neighbours.group.comment_html', what:, excerpt:)]
    end
  end

  # Where on the page of what it is on a comment is. A day's comments are in the feed, each with its own
  # anchor; the others are in a section of the page.
  def comment_anchor(comment)
    comment.commentable.is_a?(DayUpdate) ? "comment-#{comment.id}" : 'comments'
  end

  # Whose thing a comment is on, in a few words: "kate's tomato planting".
  def commented_on(thing)
    owner = thing.is_a?(Post) || thing.is_a?(Observation) ? thing.author : thing.owner
    crop = thing.is_a?(Observation) ? thing.planting&.crop : (thing.crop if thing.respond_to?(:crop))
    words = { owner: owner.login_name, crop: crop&.name }
    words[:subject] = thing.subject if thing.is_a?(Post)
    words[:name] = thing.name if thing.is_a?(Job)
    words[:date] = l(thing.day, format: '%-d %b') if thing.is_a?(DayUpdate)
    t("neighbours.comment_on.#{thing.class.name.underscore}", **words)
  end

  # "Added the front and back of a carrot seed packet", for each seed packet.
  def packet_lines(entry)
    entry.packets.group_by(&:subject).map do |seed, items|
      sides = items.map(&:side).uniq.sort_by { |side| PhotoAssociation::LABELS['Seed'].index(side) }
      crop = link_to(seed.crop.name, seed_path(seed))
      ['seed_packet', t('neighbours.group.seed_packet_html', crop:, sides: t("neighbours.packet_sides.#{sides.join('_')}"))]
    end
  end

  def image_of(photographed, link)
    { url: photographed.thumbnail_url, link:, caption: polaroid_caption(link) }
  end

  def group_key(item)
    case item.type
    when 'seed' then [item.record.tradable ? 'seed_trade' : 'seed']
    when 'transplant' then [item.record.garden.nursery? ? 'planted_out' : 'transplant', item.record.moved_to]
    else [item.type]
    end
  end

  # The things in a group as links, the same thing said once: "capsicum ×6".
  # Things are the same when they have the same name and details.
  def group_things(items)
    items.group_by { |item| [thing_name(item), thing_details(item)] }.map do |(name, details), same|
      link = link_to(name, thing_path(same.first))
      link = safe_join([link, " (#{details})"]) if details
      same.one? ? link : safe_join([link, " ×#{same.size}"])
    end
  end

  # Jobs have no page of their own, so they link to their owner's list.
  def thing_path(item)
    JOB_TYPES.include?(item.type) ? member_jobs_path(item.record.owner) : polymorphic_path(thing_record(item))
  end

  # Where something a photo is of is: its own page, or for a job, which has none,
  # its owner's list of jobs.
  def subject_path(subject)
    subject.is_a?(Job) ? member_jobs_path(subject.owner) : polymorphic_path(subject)
  end

  def thing_record(item)
    PLANTING_ABOUT.include?(item.type) ? item.record.planting : item.record
  end

  def thing_name(item)
    record = thing_record(item)
    NAMED_TYPES.include?(item.type) ? record.name : record.crop.name
  end

  def thing_details(item)
    record = item.record
    case item.type
    when 'harvest' then harvest_details(record)
    when 'observation' then observation_kind_label(record.kind).downcase if record.kind
    when 'job' then t('neighbours.group.due', date: l(record.due_date, format: '%-d %b')) if record.due_date
    end
  end

  # What they said they picked: "2 kg", "3 buckets, weighing 4 kg", "×12".
  def harvest_details(harvest)
    count = display_human_quantity(harvest)
    count = "×#{count}" if count && harvest.unit == 'individual'
    weight = display_weight(harvest)
    return count unless weight
    return weight unless count

    "#{count}, #{t('neighbours.group.weighing', weight:)}"
  end

  def sentence_of(links)
    return links.first if links.one?

    # No comma before the last one: "basil, rocket and tomato".
    and_word = t('support.array.two_words_connector')
    safe_join([safe_join(links.first(links.size - 1), t('support.array.words_connector')), links.last], and_word)
  end
end

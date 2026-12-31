# frozen_string_literal: true

# The figures for a member's year in the garden, over any period of dates: a
# calendar year, or the July to June year that ends at Matariki.
#
# A crop's varieties count as the crop: Brandywine tomatoes are tomatoes, so
# planting them after years of other tomatoes isn't a new crop. Plantings split
# off when only some of a planting was transplanted count once, with the
# planting they came from. A planting or harvest with no date goes by the day
# it was added.
#
# `to_h` is what is stored for the story. `type_metrics` is what GardenerTypes
# scores. Likes are not used for anything: almost nobody uses them.
class YearStats
  # How many days apart a crop's sowings can be and still be one run of succession sowing.
  SUCCESSION_GAP_DAYS = (14..42)
  # The length of the busiest stretch of planting a sprinter is measured over.
  SPRINT_DAYS = 90
  OTHER_POSTS = 3

  attr_reader :member, :period

  def initialize(member, period)
    @member = member
    @period = period
  end

  def to_h
    {
      big_numbers:,
      top_crop:,
      new_crops:,
      fastest_harvest:,
      months:,
      busiest_month:,
      photos:,
      posts:,
      conversations:,
      still_growing:
    }
  end

  # What each gardener type is judged on. See GardenerTypes.
  def type_metrics
    @type_metrics ||= {
      joined_in_period:       period.cover?(member.created_at&.to_date),
      planted_before:         planted_before_period?,
      plantings:              plantings.size,
      harvests:               harvests.size,
      crops_planted:          planting_crop_counts.size,
      new_crops:              new_crop_ids.size,
      top_crop_plantings:     planting_crop_counts.values.max || 0,
      succession_run:,
      seeds_saved:            seeds_saved,
      seeds_passed_on:        claims_on_stall,
      perennial_plantings:    plantings.count { |planting| planting.crop.perennial },
      active_months:          monthly_counts.count { |_month, counts| (counts[:plantings] + counts[:harvests]).positive? },
      busiest_sprint:,
      neighbourly:            year_conversations.given.size + seed_swaps + follows_made + posts_in_period.size,
      harvests_measured:      harvests.count { |harvest| harvest.quantity.present? || harvest.weight_quantity.present? },
      plantings_dated:        plantings.count { |planting| planting.planted_at.present? },
      plantings_photographed: photographed_planting_ids.size,
      **tending.type_metrics
    }
  end

  def big_numbers
    {
      plantings:     plantings.size,
      harvests:      harvests.size,
      crops:         (plantings.map(&:crop_id) + harvests.map(&:crop_id)).map { |id| root_crop_id(id) }.uniq.size,
      harvest_kg:    harvests.sum { |harvest| harvest.si_weight.to_f }.round(1),
      photos:        photos_in_period.size,
      seed_swaps:,
      jobs_done:     tending.jobs_done.size,
      observations:  tending.observations.size,
      most_observed: tending.most_observed_kind,
      new_followers: Follow.where(followed_id: member.id, created_at: times).joins(:follower).merge(Member.kept).count
    }
  end

  # The crop they planted and harvested most, with its varieties counted in.
  def top_crop
    counts = Hash.new(0)
    (plantings + harvests).each { |record| counts[root_crop_id(record.crop_id)] += 1 }
    return if counts.empty?

    crop_id = counts.max_by { |id, count| [count, -id] }.first
    crop_plantings = plantings.select { |planting| root_crop_id(planting.crop_id) == crop_id }
    crop_harvests = harvests.select { |harvest| root_crop_id(harvest.crop_id) == crop_id }
    {
      crop_id:,
      name:              crop_names[crop_id],
      plantings:         crop_plantings.size,
      harvests:          crop_harvests.size,
      varieties:         crop_plantings.filter_map { |planting| variety_of(planting) }.uniq.size,
      first_harvest_on:  crop_harvests.map { |harvest| record_date(harvest) }.min,
      **tending.for_plantings(planting_ids_of(crop_id))
    }
  end

  # Crops they planted this period and never before.
  def new_crops
    new_crop_ids.sort_by { |id| crop_names[id].to_s }.map { |id| { crop_id: id, name: crop_names[id] } }
  end

  # The planting whose first harvest came soonest after it was planted, of those first harvested this period.
  def fastest_harvest
    first_harvests = Harvest.where(owner_id: member.id).where.not(planting_id: nil).group(:planting_id).minimum(:harvested_at)
    in_period = first_harvests.select { |_planting_id, date| date && period.cover?(date) }
    candidates = Planting.where(id: in_period.keys).where.not(planted_at: nil).includes(:crop).filter_map do |planting|
      days = (in_period[planting.id] - planting.planted_at).to_i
      [planting, days] unless days.negative?
    end
    planting, days = candidates.min_by { |candidate, candidate_days| [candidate_days, candidate.id] }
    return unless planting

    { planting_id: planting.id, crop_id: planting.crop_id, name: planting.crop.name, days:,
      planted_on: planting.planted_at, harvested_on: in_period[planting.id] }
  end

  # Plantings and harvests in each month of the period, in order.
  def months
    monthly_counts.map { |month, counts| { month:, **counts } }
  end

  # The month with the most harvests, the earliest if two tie.
  def busiest_month
    month, counts = monthly_counts.select { |_month, counts| counts[:harvests].positive? }
      .max_by { |key, counts| [counts[:harvests], -months_index(key)] }
    month && { month:, harvests: counts[:harvests] }
  end

  def photos
    by_month = photos_in_period.group_by { |photo| month_key(photo.created_at.to_date) }
    {
      count:             photos_in_period.size,
      top_crop_photo_id: top_crop_photo&.id,
      monthly_photo_ids: monthly_counts.keys.filter_map { |month| by_month[month]&.max_by(&:created_at)&.id },
      most_photographed: most_photographed_crop
    }
  end

  def posts
    return { count: 0 } if posts_in_period.empty?

    comments = Comment.where(commentable_type: 'Post', commentable_id: posts_in_period.map(&:id))
      .where.not(author_id: member.id).pluck(:commentable_id, :author_id).group_by(&:first)
    most_commented = posts_in_period.select { |post| comments.key?(post.id) }
      .max_by { |post| [comments[post.id].size, post.published_at] }
    {
      count:          posts_in_period.size,
      words:          posts_in_period.sum { |post| post.body.split.size },
      most_commented: most_commented && post_summary(most_commented).merge(
        comments:   comments[most_commented.id].size,
        commenters: comments[most_commented.id].map(&:last).uniq.size
      ),
      others:         (posts_in_period - [most_commented]).max_by(OTHER_POSTS, &:published_at).map { |post| post_summary(post) },
      top_crop:       most_mentioned_crop
    }
  end

  def conversations
    year_conversations.to_h
  end

  # Plantings still in the ground at the end of the period. As Planting#finished? has it, one with a finish date is
  # finished from that day, whether or not it was ticked as finished.
  def still_growing
    Planting.where(owner_id: member.id, source_planting_id: nil, failed: false)
      .where(planted_at: ..period.end)
      .where('plantings.finished_at > ? OR (plantings.finished_at IS NULL AND plantings.finished = FALSE)', period.end)
      .count
  end

  # Plantings, harvests, jobs done and observations in each month of the period, keyed by "2026-03".
  def monthly_counts
    @monthly_counts ||= begin
      counts = period_months.index_with { { plantings: 0, harvests: 0, jobs_done: 0, observations: 0 } }
      plantings.each { |planting| counts[month_key(record_date(planting))][:plantings] += 1 }
      harvests.each { |harvest| counts[month_key(record_date(harvest))][:harvests] += 1 }
      tending.jobs_done.each { |job| counts[month_key(tending.job_date(job))][:jobs_done] += 1 }
      tending.observations.each { |observation| counts[month_key(tending.observation_date(observation))][:observations] += 1 }
      counts
    end
  end

  # The longest run of one crop sown again and again, each sowing 14 to 42 days after the one before.
  def succession_run
    plantings.select(&:planted_at).group_by { |planting| root_crop_id(planting.crop_id) }.values.map do |crop_plantings|
      dates = crop_plantings.map(&:planted_at).uniq.sort
      runs = []
      dates.each_with_index do |date, index|
        earlier = (0...index).select { |before| SUCCESSION_GAP_DAYS.cover?((date - dates[before]).to_i) }
        runs << ((earlier.map { |before| runs[before] }.max || 0) + 1)
      end
      runs.max
    end.max || 0
  end

  # The most plantings within any 90 days.
  def busiest_sprint
    dates = plantings.map { |planting| record_date(planting) }.sort
    first = 0
    dates.each_index.map do |last|
      first += 1 while (dates[last] - dates[first]).to_i >= SPRINT_DAYS
      last - first + 1
    end.max || 0
  end

  private

  def plantings
    @plantings ||= Planting.where(owner_id: member.id, source_planting_id: nil)
      .where('COALESCE(plantings.planted_at, CAST(plantings.created_at AS date)) BETWEEN ? AND ?', period.begin, period.end)
      .includes(:crop).to_a
  end

  def harvests
    @harvests ||= Harvest.where(owner_id: member.id)
      .where('COALESCE(harvests.harvested_at, CAST(harvests.created_at AS date)) BETWEEN ? AND ?', period.begin, period.end)
      .to_a
  end

  # Photos of seed packets are records, not pictures of the garden, so they're left out.
  def photos_in_period
    @photos_in_period ||= Photo.where(owner_id: member.id, created_at: times)
      .where.not(id: PhotoAssociation.of_packets.select(:photo_id)).to_a
  end

  def posts_in_period
    @posts_in_period ||= Post.where(author_id: member.id, published_at: times).order(:published_at).to_a
  end

  def times
    period.begin.beginning_of_day..period.end.end_of_day
  end

  def record_date(record)
    date = record.is_a?(Harvest) ? record.harvested_at : record.planted_at
    date || record.created_at.to_date
  end

  def month_key(date)
    date.strftime('%Y-%m')
  end

  def period_months
    @period_months ||= (period.begin.beginning_of_month..period.end).map { |date| month_key(date) }.uniq
  end

  def months_index(key)
    period_months.index(key)
  end

  def planting_crop_counts
    @planting_crop_counts ||= plantings.map { |planting| root_crop_id(planting.crop_id) }.tally
  end

  def new_crop_ids
    @new_crop_ids ||= begin
      before = Planting.where(owner_id: member.id)
        .where('COALESCE(plantings.planted_at, CAST(plantings.created_at AS date)) < ?', period.begin)
        .distinct.pluck(:crop_id).map { |id| root_crop_id(id) }
      planting_crop_counts.keys - before
    end
  end

  def planted_before_period?
    Planting.where(owner_id: member.id)
      .exists?(['COALESCE(plantings.planted_at, CAST(plantings.created_at AS date)) < ?', period.begin])
  end

  # All their plantings of a crop and its varieties, whenever planted, as a perennial is tended for years.
  def planting_ids_of(crop_id)
    Planting.where(owner_id: member.id).pluck(:id, :crop_id).filter_map { |id, planted_id| id if root_crop_id(planted_id) == crop_id }
  end

  # A planting's variety, or the name of the variety crop it was planted as.
  def variety_of(planting)
    planting.variety.presence || (planting.crop.name if root_crop_id(planting.crop_id) != planting.crop_id)
  end

  # The crop at the top of a crop's family tree: tomato for Brandywine tomato.
  def root_crop_id(crop_id)
    @root_crop_ids ||= {}
    @root_crop_ids[crop_id] ||= begin
      seen = [crop_id]
      while (parent_id = crop_parents[seen.last]) && seen.exclude?(parent_id)
        seen << parent_id
      end
      seen.last
    end
  end

  # Each crop's parent, loaded a generation at a time as crops are looked up.
  def crop_parents
    @crop_parents ||= Hash.new do |hash, id|
      Crop.unscoped.where(id:).pluck(:id, :parent_id, :name).each do |crop_id, parent_id, name|
        hash[crop_id] = parent_id
        crop_names_cache[crop_id] = name
      end
      hash[id] = nil unless hash.key?(id)
      hash[id]
    end
  end

  def crop_names
    @crop_names ||= Hash.new do |hash, id|
      crop_parents[id]
      hash[id] = crop_names_cache[id]
    end
  end

  def crop_names_cache
    @crop_names_cache ||= {}
  end

  def seeds_saved
    Seed.where(owner_id: member.id)
      .where("seeds.parent_planting_id IS NOT NULL OR seeds.source = 'my own seed saving'")
      .where('COALESCE(seeds.saved_at, CAST(seeds.created_at AS date)) BETWEEN ? AND ?', period.begin, period.end)
      .count
  end

  # Packets friends claimed from their stall this period.
  def claims_on_stall
    @claims_on_stall ||= Claim.joins(stall_seed: :stall).where(stalls: { member_id: member.id }, created_at: times).count
  end

  def seed_swaps
    claims_on_stall + Claim.where(member_id: member.id, created_at: times).count
  end

  def follows_made
    Follow.where(follower_id: member.id, created_at: times).count
  end

  def photographed_planting_ids
    PhotoAssociation.where(photographable_type: 'Planting', photographable_id: plantings.map(&:id))
      .distinct.pluck(:photographable_id)
  end

  # The newest photo this period of their top crop.
  def top_crop_photo
    crop_id = top_crop&.dig(:crop_id)
    return unless crop_id

    associated = PhotoAssociation.where(photo_id: photos_in_period.map(&:id)).where.not(crop_id: nil).pluck(:photo_id, :crop_id)
    ids = associated.select { |_photo_id, photo_crop_id| root_crop_id(photo_crop_id) == crop_id }.map(&:first)
    photos_in_period.select { |photo| ids.include?(photo.id) }.max_by { |photo| [photo.created_at, photo.id] }
  end

  def most_photographed_crop
    associated = PhotoAssociation.where(photo_id: photos_in_period.map(&:id)).where.not(crop_id: nil).pluck(:photo_id, :crop_id)
    counts = associated.map { |photo_id, crop_id| [photo_id, root_crop_id(crop_id)] }.uniq.map(&:last).tally
    crop_id, count = counts.max_by { |id, crop_count| [crop_count, -id] }
    crop_id && { crop_id:, name: crop_names[crop_id], photos: count }
  end

  def most_mentioned_crop
    counts = CropPost.where(post_id: posts_in_period.map(&:id)).pluck(:crop_id).tally
    crop_id, count = counts.max_by { |id, crop_count| [crop_count, -id] }
    crop_id && { crop_id:, name: crop_names[crop_id], posts: count }
  end

  # Without its title, which is looked up when it is shown, so that the title of a deleted post goes with it.
  def post_summary(post)
    { post_id: post.id, month: month_key(post.published_at.to_date) }
  end

  def tending
    @tending ||= YearTending.new(member, period)
  end

  def year_conversations
    @year_conversations ||= YearConversations.new(member, times)
  end
end

# frozen_string_literal: true

# What a signed-in member sees on the home page: their own garden's numbers,
# what is ready, and what gardeners at their latitude are sowing this month.
#
# How much of it we show depends on how much they have recorded, so #stage
# tells the views whether this is someone's first visit, their first year of
# data, or years of it.
class MemberDashboard
  NEARBY_KM = 150
  LATITUDE_BAND = 5

  attr_reader :member

  def initialize(member, today: Time.zone.today)
    @member = member
    @today = today
  end

  # :new (nothing planted yet), :novice (first year of data), :veteran.
  def stage
    @stage ||= if first_planted_on.nil?
                 :new
               elsif first_planted_on > 1.year.ago.to_date
                 :novice
               else
                 :veteran
               end
  end

  def first_planted_on
    return @first_planted_on if defined?(@first_planted_on)

    @first_planted_on = member.plantings.minimum(:planted_at)&.to_date
  end

  def years_growing
    return unless first_planted_on

    [((@today - first_planted_on) / 365.25).floor, 1].max
  end

  def located?
    member.latitude.present?
  end

  def gardens
    @gardens ||= member.gardens.active.order_by_name.to_a
  end

  def growing
    @growing ||= PlantingPreloader.load(member.plantings.current.order(planted_at: :desc))
  end

  # Plantings we expect to have something to pick by now.
  def ready
    @ready ||= growing.select(&:harvest_time?)
  end

  # What they could record a harvest from: what is growing, with what is
  # ready to pick first.
  def harvest_choices
    ready + (growing - ready)
  end

  # How many plantings in the last twelve months, and in the twelve before those with years_back: 1. The same for harvests
  # and for the kilograms harvested.
  def plantings_count(years_back: 0)
    within = twelve_months(years_back)
    planted_on.count { |date| within.cover?(date) }
  end

  def harvests_count(years_back: 0)
    within = twelve_months(years_back)
    harvested.count { |date, _weight| within.cover?(date) }
  end

  def kilograms(years_back: 0)
    within = twelve_months(years_back)
    harvested.sum { |date, weight| within.cover?(date) ? weight.to_f : 0 }.round
  end

  # How much one of those totals, such as :kilograms, has gone up or down since the twelve months before.
  def change_in(total)
    public_send(total) - public_send(total, years_back: 1)
  end

  def seed_varieties
    @seed_varieties ||= member.seeds.current.distinct.count(:crop_id)
  end

  # The first day of each month of their first year, from the one they first planted in. It runs on to the month we are in
  # when that is the same month a year later.
  def first_year_months
    first = [first_planted_on, @today].min.beginning_of_month
    (0..12).map { |count| first >> count }.select { |month| month < first.next_year || month <= @today }
  end

  # Ten degrees of latitude centred, to the nearest five, on the member.
  def band
    @band ||= begin
      centre = (member.latitude / LATITUDE_BAND).round * LATITUDE_BAND
      ((centre - LATITUDE_BAND)..(centre + LATITUDE_BAND))
    end
  end

  # Crops gardeners at this latitude are planting this month, most planted
  # first, leaving out what the member is already growing or has said is not
  # for them.
  def suggestions_enabled?
    member.suggest_crops
  end

  def easy_to_sow(limit = 3)
    return [] unless suggestions_enabled?

    crops_from(sowing_candidates, limit)
  end

  # The crops gardeners within NEARBY_KM of the member plant in any of the months, in any year, most planted first, leaving
  # out what the member is growing or has said is not for them. For a season's months. Without a limit it gives all it holds.
  def sowing_in(months, limit = 12)
    return [] unless suggestions_enabled? && located?

    candidates = Rails.cache.fetch(['sowing-near', *WeatherReading.grid_point(member.latitude, member.longitude), months, @today.year],
                                   expires_in: 6.hours) do
      most_planted(months, gardens: { id: nearby_garden_ids })
    end
    crops_from(candidates, limit, leave_out_growing: false)
  end

  # The ids of the crops gardeners within NEARBY_KM have planted, counting a variety as planting its parent crop.
  def crop_ids_planted_nearby
    return [] unless located?

    crop_ids_of(Planting.where(garden_id: nearby_garden_ids))
  end

  # The same for the people the member follows.
  def crop_ids_planted_by_followed
    crop_ids_of(Planting.where(owner_id: followed_ids))
  end

  # The same for the member's own plantings, in any year.
  def crop_ids_planted
    crop_ids_of(member.plantings)
  end

  # The ids of the crops the member has seeds of that aren't used up, counting a variety's seeds as seeds of its parent crop.
  def crop_ids_with_seeds
    crop_ids_of(member.seeds.active)
  end

  # Whether the member has a planting growing of the crop, or of a variety of it.
  def growing?(crop)
    @growing_crop_ids ||= growing.flat_map { |planting| [planting.crop_id, planting.crop.parent_id] }.compact.to_set
    @growing_crop_ids.include?(crop.id)
  end

  # { crop id => the years before this one the member planted it in, oldest first }, for the crops given, counting a variety of
  # a crop as growing it. Crops they have not planted in an earlier year are left out.
  def grown_in_past(crop_ids)
    return {} if crop_ids.empty?

    rows = member.plantings.joins(:crop).where(plantings: { planted_at: ...@today.beginning_of_year })
      .where('plantings.crop_id IN (:ids) OR crops.parent_id IN (:ids)', ids: crop_ids)
      .pluck('plantings.crop_id', 'crops.parent_id', 'plantings.planted_at')
    rows.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(crop_id, parent_id, planted_at), found|
      [crop_id, parent_id].compact.select { |id| crop_ids.include?(id) }.each { |id| found[id] |= [planted_at.year] }
    end.transform_values(&:sort)
  end

  # { crop id => login names of the people the member follows who have it growing }, for the crops given, counting a variety
  # of a crop as growing it. Crops no one they follow is growing are left out.
  def followed_growing(crop_ids)
    return {} if crop_ids.empty? || followed_ids.empty?

    rows = Planting.current.joins(:crop).where(owner_id: followed_ids)
      .where('plantings.crop_id IN (:ids) OR crops.parent_id IN (:ids)', ids: crop_ids)
      .distinct.pluck('plantings.crop_id', 'crops.parent_id', 'members.login_name')
    rows.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(crop_id, parent_id, name), found|
      [crop_id, parent_id].compact.select { |id| crop_ids.include?(id) }.each { |id| found[id] |= [name] }
    end
  end

  # The people they follow, and those near them, who have been active lately.
  def active_neighbours
    ActiveNeighbours.new(member).people
  end

  def dismissed_count
    dismissed_crop_ids.size
  end

  def suggested_crop
    easy_to_sow(1).first
  end

  def jobs_today_or_tomorrow?
    jobs_today_or_tomorrow_count.positive?
  end

  def jobs_today_or_tomorrow_count
    @jobs_today_or_tomorrow_count ||= member.jobs.active.where(due_date: @today..(@today + 1.day)).count
  end

  private

  # The crops of the candidates, in their order, without those dismissed, and without those growing unless they are to show.
  def crops_from(candidates, limit, leave_out_growing: true)
    ids = candidates.pluck(:crop_id) - dismissed_crop_ids
    ids -= growing.map(&:crop_id) if leave_out_growing
    crops = Crop.approved.where(id: ids).index_by(&:id)
    found = ids.filter_map { |id| crops[id] }
    limit ? found.first(limit) : found
  end

  # The twelve months up to today, or the twelve that ended that many years before.
  def twelve_months(years_back)
    (@today - (years_back + 1).years + 1.day)..(@today - years_back.years)
  end

  # The dates planted, since the start of the twelve months before the last ones.
  def planted_on
    @planted_on ||= member.plantings.where(planted_at: twelve_months(1).begin..).pluck(:planted_at)
  end

  # The same for harvests, each date with its weight in kilograms, if it was weighed.
  def harvested
    @harvested ||= member.harvests.where(harvested_at: twelve_months(1).begin..).pluck(:harvested_at, :si_weight)
  end

  def dismissed_crop_ids
    @dismissed_crop_ids ||= member.crop_dismissals.pluck(:crop_id)
  end

  def sowing_candidates
    return [] unless located?

    Rails.cache.fetch(['sowing-candidates', band, @today.month, @today.year], expires_in: 6.hours) do
      most_planted(@today.month, gardens: { latitude: band })
    end
  end

  # The ids of the crops of the plantings or seeds, and of their parent crops.
  def crop_ids_of(records)
    records.joins(:crop).distinct.pluck('crops.id', 'crops.parent_id').flatten.compact.uniq
  end

  def followed_ids
    @followed_ids ||= member.followed.pluck(:id)
  end

  # The gardens, other than nurseries, within NEARBY_KM of the member.
  def nearby_garden_ids
    Garden.located_for_weather.near([member.latitude, member.longitude], NEARBY_KM, units: :km).reorder(nil).pluck(:id)
  end

  # The crops planted most in the gardens in a month, given as its number, or in several, in any year, most planted first.
  def most_planted(month, gardens:)
    Planting.joins(:crop, :garden).where(gardens:)
      .where('EXTRACT(MONTH FROM plantings.planted_at) IN (?)', Array(month))
      .group('crops.id', 'crops.name').order(Arel.sql('COUNT(*) DESC')).limit(40).count
      .map { |(crop_id, name), count| { crop_id:, name:, count: } }
  end
end

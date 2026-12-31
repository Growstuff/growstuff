# frozen_string_literal: true

# A member's year in the garden: the figures each card shows, worked out from
# the stats YearStats stored, and the splash that tells them it is ready.
module YearSummariesHelper
  # The numbers each gardener type's evidence line is worded from, out of their type metrics.
  TYPE_EVIDENCE = {
    'experimenter'      => ->(m) { { count: m[:new_crops] } },
    'devotee'           => ->(m) { { percent: year_summary_percent(m[:top_crop_plantings], m[:plantings]) } },
    'harvester'         => ->(m) { { count: m[:harvests], per_planting: GardenerTypes.harvests_per_planting(m).round(1) } },
    'succession_sower'  => ->(m) { { count: m[:succession_run] } },
    'seed_saver'        => ->(m) { { count: m[:seeds_saved] + m[:seeds_passed_on] } },
    'perennial_planner' => ->(m) { { percent: year_summary_percent(m[:perennial_plantings], m[:plantings]) } },
    'year_rounder'      => ->(m) { { count: m[:active_months] } },
    'season_sprinter'   => ->(m) { { percent: year_summary_percent(m[:busiest_sprint], m[:plantings]) } },
    'neighbourly_one'   => ->(m) { { count: m[:neighbourly] } },
    'record_keeper'     => ->(m) { { percent: (GardenerTypes.record_completeness(m) * 100).round } },
    'organiser'         => ->(m) { { count: m[:planned_jobs_done], planned: m[:planned_jobs] } },
    'observer'          => ->(m) { { count: m[:observations], plantings: m[:observed_plantings] } },
    'new_shoot'         => ->(m) { { count: m[:plantings] } },
    'steady_gardener'   => ->(m) { { count: m[:plantings] + m[:harvests] } }
  }.freeze

  # The Font Awesome icon drawn for each gardener type.
  TYPE_ICONS = {
    'experimenter'      => 'flask',
    'devotee'           => 'heart',
    'harvester'         => 'basket-shopping',
    'succession_sower'  => 'repeat',
    'seed_saver'        => 'jar',
    'perennial_planner' => 'tree',
    'year_rounder'      => 'calendar-days',
    'season_sprinter'   => 'bolt',
    'neighbourly_one'   => 'people-group',
    'record_keeper'     => 'book-open',
    'organiser'         => 'list-check',
    'observer'          => 'binoculars',
    'new_shoot'         => 'seedling',
    'steady_gardener'   => 'leaf'
  }.freeze

  def self.year_summary_percent(part, whole)
    (GardenerTypes.share(part, whole) * 100).round
  end

  def year_summary_type_icon(type, css_class = nil)
    icon('fas', TYPE_ICONS.fetch(type, 'seedling'), class: css_class)
  end

  # The line under a gardener type saying why they got it, such as "8 crops you'd never grown before".
  def year_summary_evidence(summary, type)
    metrics = summary.stats.dig('types', 'metrics').to_h.symbolize_keys
    rule = TYPE_EVIDENCE[type]
    return if metrics.empty? || rule.nil?

    t("year_summaries.types.#{type}.evidence", **rule.call(metrics))
  end

  # The smaller numbers under the big ones, such as "86 photos · 3 seed swaps", leaving out any that are none.
  def year_summary_supporting(big)
    %w(photos seed_swaps jobs_done observations new_followers).filter_map do |key|
      count = big[key].to_i
      t("year_summaries.show.numbers.#{key}", count:) if count.positive?
    end.join(' · ')
  end

  # Each month's plantings and harvests, with bar heights as a percentage of the busiest month's, to the nearest 5.
  def year_summary_months(stats)
    months = stats['months'].to_a
    top = months.flat_map { |month| [month['plantings'], month['harvests']] }.max.to_i
    busiest = stats.dig('busiest_month', 'month')
    months.map do |month|
      { label:     l(Date.strptime(month['month'], '%Y-%m'), format: '%b'),
        plantings: month['plantings'], harvests: month['harvests'],
        plantings_height: bar_height(month['plantings'], top), harvests_height: bar_height(month['harvests'], top),
        busiest: month['month'] == busiest }
    end
  end

  # "March 2026", from "2026-03".
  def year_summary_month_name(key)
    l(Date.strptime(key, '%Y-%m'), format: '%B %Y')
  end

  # The summary to tell the signed-in member about, if one is waiting, except on the summary pages themselves.
  def waiting_year_summary
    YearSummary.waiting_for(current_member) if member_signed_in? && controller_name != 'year_summaries'
  end

  # When the top crop first flowered and was first harvested, as a sentence, for those that are known.
  def year_summary_top_crop_dates(top)
    %w(first_flowered first_harvest).filter_map do |key|
      date = top["#{key}_on"]
      t("year_summaries.show.top_crop.#{key}", date: l(date.to_date, format: '%-d %B')) if date
    end.join(' ')
  end

  # The people they exchanged most comments with, who are still members, and how many comments went between them.
  def year_summary_people(conversations)
    people = conversations['top_people'].to_a
    members = Member.kept.where(id: people.pluck('member_id')).index_by(&:id)
    people.filter_map do |person|
      member = members[person['member_id']]
      [member, person['given'].to_i + person['received'].to_i] if member
    end
  end

  # The posts of some entries in the stats, each with its entry, leaving out any deleted since.
  def year_summary_posts(entries)
    entries = entries.to_a.compact
    posts = Post.where(id: entries.pluck('post_id')).index_by(&:id)
    entries.filter_map { |entry| [posts[entry['post_id']], entry] if posts.key?(entry['post_id']) }
  end

  # The photos for the montage: the top crop's first, then one a month.
  def year_summary_photos(stats)
    ids = [stats.dig('photos', 'top_crop_photo_id'), *stats.dig('photos', 'monthly_photo_ids')].compact.uniq
    photos = Photo.where(id: ids).index_by(&:id)
    ids.filter_map { |id| photos[id] }
  end

  private

  # In steps of 5%, as the bars' heights are classes.
  def bar_height(count, top)
    top.positive? ? (20.0 * count / top).round * 5 : 0
  end
end

# frozen_string_literal: true

# Picks each active member's gardener type for a period from their
# YearStats#type_metrics.
#
# A member must pass a type's minimums first. Each type's score is then a
# percentile against every active member in the period: the share of them
# scoring the same or less. The highest percentile wins, and a tie goes to the
# type fewer members qualified for. A runner-up is given when another type they
# qualify for is at the 75th percentile or above. Members who joined during the
# period are always the new shoot; anyone who qualifies for nothing is a steady
# gardener.
#
# The rare grower needs other members' plantings nearby, and comes in a later
# phase, so it isn't given yet.
class GardenerTypes
  NEW_SHOOT = 'new_shoot'
  STEADY = 'steady_gardener'
  RUNNER_UP_PERCENTILE = 75

  Type = Struct.new(:qualifies, :score)

  # In the order they are shown, which settles any tie left after the rules.
  TYPES = {
    'experimenter'      => Type.new(
      ->(m) { m[:new_crops] >= 5 && share(m[:new_crops], m[:crops_planted]) >= 0.25 && m[:planted_before] },
      ->(m) { m[:new_crops] }
    ),
    'devotee'           => Type.new(
      ->(m) { m[:plantings] >= 6 && share(m[:top_crop_plantings], m[:plantings]) >= 0.35 },
      ->(m) { share(m[:top_crop_plantings], m[:plantings]) }
    ),
    'harvester'         => Type.new(
      ->(m) { m[:harvests] >= 30 && harvests_per_planting(m) >= 3 },
      ->(m) { harvests_per_planting(m) }
    ),
    'succession_sower'  => Type.new(
      ->(m) { m[:succession_run] >= 3 },
      ->(m) { m[:succession_run] }
    ),
    'seed_saver'        => Type.new(
      ->(m) { m[:seeds_saved] + m[:seeds_passed_on] >= 5 },
      ->(m) { m[:seeds_saved] + m[:seeds_passed_on] }
    ),
    'perennial_planner' => Type.new(
      ->(m) { m[:perennial_plantings] >= 4 && share(m[:perennial_plantings], m[:plantings]) >= 0.4 },
      ->(m) { share(m[:perennial_plantings], m[:plantings]) }
    ),
    'year_rounder'      => Type.new(
      ->(m) { m[:active_months] >= 10 },
      ->(m) { [m[:active_months], m[:plantings] + m[:harvests]] }
    ),
    'season_sprinter'   => Type.new(
      ->(m) { m[:plantings] >= 8 && share(m[:busiest_sprint], m[:plantings]) >= 0.7 },
      ->(m) { share(m[:busiest_sprint], m[:plantings]) }
    ),
    'neighbourly_one'   => Type.new(
      ->(m) { m[:neighbourly] >= 10 },
      ->(m) { m[:neighbourly] }
    ),
    'organiser'         => Type.new(
      ->(m) { m[:planned_jobs_done] >= 10 && share(m[:planned_jobs_done], m[:planned_jobs]) >= 0.7 },
      ->(m) { m[:planned_jobs_done] }
    ),
    'observer'          => Type.new(
      ->(m) { m[:observations] >= 10 && m[:observed_plantings] >= 3 },
      ->(m) { m[:observations] }
    ),
    'record_keeper'     => Type.new(
      lambda { |m|
        m[:plantings] + m[:harvests] >= 20 && m[:harvests].positive? &&
          share(m[:harvests_measured], m[:harvests]) >= 0.8 &&
          share(m[:plantings_dated], m[:plantings]) > 0.5 && share(m[:plantings_photographed], m[:plantings]) > 0.5
      },
      ->(m) { record_completeness(m) }
    )
  }.freeze

  def self.share(part, whole)
    whole.to_i.positive? ? part.to_f / whole : 0.0
  end

  # A member who harvested without planting this period, as from perennials planted before it, counts as one planting.
  def self.harvests_per_planting(metrics)
    metrics[:harvests].to_f / [metrics[:plantings], 1].max
  end

  def self.record_completeness(metrics)
    [share(metrics[:harvests_measured], metrics[:harvests]),
     share(metrics[:plantings_dated], metrics[:plantings]),
     share(metrics[:plantings_photographed], metrics[:plantings])].sum / 3
  end

  # metrics_by_member: each active member's id and type metrics.
  def initialize(metrics_by_member)
    @metrics = metrics_by_member
  end

  # The gardener type, runner-up, and each qualifying type's percentile, for one member.
  def for(member_id)
    metrics = @metrics.fetch(member_id)
    ranked = qualified_types(member_id).sort_by { |type| [-percentile(type, member_id), qualifier_counts[type], type_order(type)] }
    winner = metrics[:joined_in_period] ? NEW_SHOOT : ranked.first || STEADY
    runner_up = (ranked - [winner]).find { |type| percentile(type, member_id) >= RUNNER_UP_PERCENTILE }
    {
      gardener_type:  winner,
      runner_up_type: runner_up,
      percentiles:    ranked.index_with { |type| percentile(type, member_id).round(1) }
    }
  end

  def percentile(type, member_id)
    @percentiles ||= Hash.new do |hash, key|
      scores = all_scores(key)
      hash[key] = @metrics.keys.index_with do |id|
        100.0 * scores.count { |score| (score <=> scores_by_member(key)[id]) <= 0 } / scores.size
      end
    end
    @percentiles[type][member_id]
  end

  # How many active members passed each type's minimums.
  def qualifier_counts
    @qualifier_counts ||= TYPES.keys.index_with { |type| @metrics.keys.count { |id| qualified_types(id).include?(type) } }
  end

  private

  def qualified_types(member_id)
    @qualified ||= Hash.new { |hash, id| hash[id] = TYPES.select { |_type, rule| rule.qualifies.call(@metrics[id]) }.keys }
    @qualified[member_id]
  end

  def scores_by_member(type)
    @scores ||= Hash.new { |hash, key| hash[key] = @metrics.transform_values { |metrics| TYPES[key].score.call(metrics) } }
    @scores[type]
  end

  def all_scores(type)
    scores_by_member(type).values
  end

  def type_order(type)
    TYPES.keys.index(type)
  end
end

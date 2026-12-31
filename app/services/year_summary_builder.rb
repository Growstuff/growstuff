# frozen_string_literal: true

# Builds the year summaries of one edition for every member active in its
# period: those who signed in since it began and have a planting in it. A member's
# gardener type is scored against all the others, so they are built together.
# Building again replaces them, and removes the summaries of members no longer
# active, as when they deleted their records.
class YearSummaryBuilder
  attr_reader :edition, :period

  def initialize(edition, period: YearSummary.period_for(edition), progress: nil)
    raise ArgumentError, "Unknown edition #{edition}" unless period

    @edition = edition
    @period = period
    @progress = progress
  end

  # Returns how many summaries it built.
  def build_all
    stats = active_members.to_h { |member| [member.id, YearStats.new(member, period)] }
    types = GardenerTypes.new(stats.transform_values(&:type_metrics))
    now = Time.current
    stats.each do |member_id, member_stats|
      save(member_id, member_stats.to_h.merge(types: types.for(member_id).merge(metrics: member_stats.type_metrics)), now)
    end
    YearSummary.where(edition:).where.not(member_id: stats.keys).destroy_all
    stats.size
  end

  # Tells each member whose summary is built, and who hasn't been told, that it is ready. Returns how many were told.
  def notify_all
    YearSummary.where(edition:, notified_at: nil).includes(:member).find_each.count do |summary|
      YearSummaryNotifier.with(record: summary).deliver(summary.member)
      summary.update!(notified_at: Time.current)
    end
  end

  # Members who signed in since the period began and have a planting in it.
  def active_members
    Member.kept
      .where('members.current_sign_in_at >= :start OR members.last_sign_in_at >= :start', start: period.begin.beginning_of_day)
      .where(id: planters)
  end

  private

  def planters
    Planting.where(source_planting_id: nil)
      .where('COALESCE(plantings.planted_at, CAST(plantings.created_at AS date)) BETWEEN ? AND ?', period.begin, period.end)
      .select(:owner_id)
  end

  def save(member_id, stats, now)
    summary = YearSummary.find_or_initialize_by(member_id:, edition:)
    summary.update!(period_start: period.begin, period_end: period.end, stats:, generated_at: now,
                    gardener_type: stats[:types][:gardener_type], runner_up_type: stats[:types][:runner_up_type])
    @progress&.call("#{summary.member.login_name}: #{summary.gardener_type}")
  end
end

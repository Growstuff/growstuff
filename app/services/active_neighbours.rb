# frozen_string_literal: true

# Who has lately been active, among the people a member follows and those near them, in brief: how much each has done and
# when they last did any. It only counts what they did, so it is much lighter than the feed of Neighbours.
class ActiveNeighbours
  # How many days back it looks, and how many people it gives.
  DAYS = 30
  SHOWN = 5
  # The kinds of thing it counts apart. It counts the rest together, as updates.
  COUNTED_APART = %w(planting harvest seed photo).freeze

  # tag: :following, :near or nil. counts: how many of each kind of thing they did, as { 'planting' => 3, 'update' => 1 }.
  Person = Data.define(:member, :tag, :counts, :last_day)

  def initialize(member)
    @neighbours = Neighbours.new(member)
  end

  # The people they follow and then those nearby, who are within the wider of Neighbours::RADII_KM, latest first.
  def people
    @people ||= begin
      rows = Rails.cache.fetch(@neighbours.cache_key('active'), expires_in: 10.minutes) { find_people }
      members = Member.where(id: rows.pluck(:id)).index_by(&:id)
      rows.filter_map { |row| Person.new(member: members[row[:id]], **row.except(:id)) if members[row[:id]] }
    end
  end

  private

  # The people as plain data, so they can be cached.
  def find_people
    found = event_counts.group_by(&:first).map do |id, rows|
      { id:, tag: @neighbours.tag_for(id), counts: counts_of(rows), last_day: rows.map(&:last).max.to_date }
    end
    found.sort_by { |person| [person[:tag] == :following ? 0 : 1, -person[:last_day].jd] }.first(SHOWN)
  end

  def counts_of(rows)
    rows.group_by { |_id, kind| COUNTED_APART.include?(kind) ? kind : 'update' }.transform_values { |group| group.sum(&:third) }
  end

  # [owner id, kind of event, how many, when the last was] for each kind of thing each of them did. As in the feed, comments
  # count only for the people they follow.
  def event_counts
    followed = @neighbours.followed_ids
    ids = Member.confirmed.where(id: followed | nearby_ids).ids
    return [] if ids.empty?

    TimelineService.by(ids, kinds: @neighbours.feed_kinds - %i(day_update), commenter_ids: followed)
      .where('event_at BETWEEN ? AND ?', DAYS.days.ago.beginning_of_day, Time.zone.now.end_of_day)
      .reorder(nil).group(:owner_id, :event_type)
      .pluck(:owner_id, *%w(event_type COUNT(*) MAX(event_at)).map { |sql| Arel.sql(sql) })
  end

  def nearby_ids
    @neighbours.rings.reject { |ring| ring.key == :anywhere }.flat_map { |ring| ring.people.map(&:id) }
  end
end

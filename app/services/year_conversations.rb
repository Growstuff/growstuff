# frozen_string_literal: true

# The comments a member wrote and was sent over a period, for the conversations
# card of their year in the garden. Comments on their own things don't count
# either way.
class YearConversations
  # Comments go on many kinds of things; this is whose each kind is.
  COMMENTABLE_OWNERS = {
    'Post'        => %w(posts author_id),
    'Photo'       => %w(photos owner_id),
    'Planting'    => %w(plantings owner_id),
    'Harvest'     => %w(harvests owner_id),
    'Seed'        => %w(seeds owner_id),
    'Observation' => %w(observations author_id),
    'Job'         => %w(jobs owner_id),
    'DayUpdate'   => %w(day_updates owner_id)
  }.freeze
  TOP_PEOPLE = 3

  def initialize(member, times)
    @member = member
    @times = times
  end

  def to_h
    people = Hash.new { |hash, id| hash[id] = { given: 0, received: 0 } }
    given.each { |row| people[row[:owner_id]][:given] += 1 }
    received.each { |row| people[row[:author_id]][:received] += 1 }
    # CropBot replies to people's seed packets, and is not someone they talked with.
    kept = Member.kept.where(id: people.keys).where.not(login_name: 'cropbot').index_by(&:id)
    top = people.select { |id, _counts| kept.key?(id) }
      .max_by(TOP_PEOPLE) { |id, counts| [counts[:given] + counts[:received], -id] }
    {
      given:                  given.size,
      received:               received.size,
      top_people:             top.map do |id, counts|
        { member_id: id, login_name: kept[id].login_name, slug: kept[id].slug, **counts }
      end,
      gardeners_commented_on: given.select { |row| row[:type] == 'Post' }.pluck(:owner_id).uniq.size
    }
  end

  # Comments they wrote on other people's things.
  def given
    @given ||= period_comments.select { |row| row[:author_id] == @member.id && row[:owner_id] != @member.id }
  end

  # Comments others wrote on their things.
  def received
    @received ||= period_comments.select { |row| row[:owner_id] == @member.id && row[:author_id] != @member.id }
  end

  private

  def period_comments
    @period_comments ||= begin
      owner = Arel.sql(commentable_owner_sql)
      Comment.where(created_at: @times)
        .where("comments.author_id = :id OR #{commentable_owner_sql} = :id", id: @member.id)
        .pluck(:author_id, owner, :commentable_type)
        .map { |author_id, owner_id, type| { author_id:, owner_id:, type: } }
    end
  end

  def commentable_owner_sql
    cases = COMMENTABLE_OWNERS.map do |type, (table, column)|
      "WHEN '#{type}' THEN (SELECT #{table}.#{column} FROM #{table} WHERE #{table}.id = comments.commentable_id)"
    end
    "(CASE comments.commentable_type #{cases.join(' ')} END)"
  end
end

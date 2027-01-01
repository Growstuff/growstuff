# frozen_string_literal: true

# Which months make up which season, for the grower's own hemisphere.
#
# A three-month season is a rough carve-up rather than an astronomical one, but
# it is what gardeners mean by "spring" and it lines up with the harvest-month
# data we hold.
module SeasonsHelper
  SEASON_MONTHS = {
    northern: { spring: [3, 4, 5], summer: [6, 7, 8], autumn: [9, 10, 11], winter: [12, 1, 2] },
    southern: { spring: [9, 10, 11], summer: [12, 1, 2], autumn: [3, 4, 5], winter: [6, 7, 8] }
  }.freeze

  # The Font Awesome icon that stands for each season, wherever a season has one.
  SEASON_ICONS = { spring: 'seedling', summer: 'sun', autumn: 'leaf', winter: 'snowflake' }.freeze

  # Nil when we don't know where they are, in which case we say nothing about
  # seasons rather than guessing at the wrong half of the world.
  def hemisphere(latitude)
    return if latitude.blank?

    latitude.to_f.negative? ? :southern : :northern
  end

  # Seasons in the order the grower lives them, starting at spring, so each
  # season is three months together rather than winter being split across the
  # ends of a January-to-December row.
  def seasons_with_months(latitude)
    half = hemisphere(latitude)
    SEASON_MONTHS[half] if half
  end

  # The season a date falls in for someone at this latitude, or nil when we
  # don't know which hemisphere they are in.
  def season_for(latitude, date = Date.current)
    half = hemisphere(latitude)
    season_in(half, date) if half
  end

  # The season a date falls in, in the given hemisphere.
  def season_in(half, date = Date.current)
    SEASON_MONTHS.fetch(half).find { |_season, months| months.include?(date.month) }.first
  end

  # The name of one of the FourSeasons, or nil when we don't know which hemisphere it is for.
  def season_name(season)
    I18n.t("seasons.#{season.name}") if season.name
  end

  # The short name of a month cut to fit a narrow chart: "J" for Jan, or the whole number in "10月".
  def month_initial(name)
    name.strip[/\A(\d+|.)/]
  end

  # "Spring in Wellington · October · 41°S", leaving out whatever we don't know.
  def season_summary(member, date = Date.current)
    return if member.latitude.blank?

    season = I18n.t("seasons.#{season_for(member.latitude, date)}")
    place = member.location.presence
    degrees = "#{member.latitude.to_f.abs.round}°#{member.latitude.to_f.negative? ? 'S' : 'N'}"
    [place ? I18n.t('seasons.in_place', season:, place:) : season, I18n.l(date, format: '%B'), degrees].join(' · ')
  end
end

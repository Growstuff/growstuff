# frozen_string_literal: true

# Roughly where a member gardens, for working out when to sow there: enough to find it on the map on a seed packet,
# and little more, as it is sent to an AI service: the last two parts of the location they gave, which are the region
# and country when it was found on the map, and the latitude to a whole degree.
class GrowingArea
  delegate :located?, :location, :latitude, to: :@member

  def initialize(member)
    @member = member
  end

  # Nothing, if they haven't said where they are.
  def as_json(*)
    return unless located? && place.present?

    { place:, latitude: latitude.round, seasons: SeasonsHelper::SEASON_MONTHS[latitude.negative? ? :southern : :northern] }
  end

  private

  # Without any part that has a number, such as a street address or postcode.
  def place
    location.split(',').map(&:squish).reject { |part| part.blank? || part.match?(/\d/) }.last(2).join(', ')
  end
end

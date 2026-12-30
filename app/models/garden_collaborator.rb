# frozen_string_literal: true

class GardenCollaborator < ApplicationRecord
  belongs_to :member
  belongs_to :garden

  default_scope { where(member_id: Member.select(:id)) } # Only those who still have an account

  validates :member_id, uniqueness: { scope: :garden }
  validate :not_garden_owner

  def not_garden_owner
    return unless member
    return unless garden

    errors.add(:member_id, :cannot_be_garden_owner) if garden.owner == member
  end

  def member_slug
    @member&.slug
  end

  def member_slug=(_slug)
    member_slug
  end
end

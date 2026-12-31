# frozen_string_literal: true

# A member's year in the garden is ready: "CropBot has your 2026 garden". The record is their YearSummary.
# In the bell only, as it goes to every active member at once.
class YearSummaryNotifier < ApplicationNotifier
  self.delivery_methods = delivery_methods.except(:email)

  def acting_member
    Member.cropbot
  end
end

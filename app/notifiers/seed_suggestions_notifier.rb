# frozen_string_literal: true

# CropBot has read a member's seed packet and has facts to suggest for it. The record is the seed. In the bell
# only: many packets are read at once, which would be as many emails.
class SeedSuggestionsNotifier < ApplicationNotifier
  self.delivery_methods = delivery_methods.except(:email)

  def acting_member
    Member.find_by(login_name: 'cropbot')
  end
end

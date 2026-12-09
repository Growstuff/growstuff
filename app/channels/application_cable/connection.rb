# frozen_string_literal: true

module ApplicationCable
  # A browser connects as the member who is signed in, by the session it already has. Anyone else is turned away.
  class Connection < ActionCable::Connection::Base
    identified_by :current_member

    def connect
      self.current_member = env['warden']&.user(:member) || reject_unauthorized_connection
    end
  end
end

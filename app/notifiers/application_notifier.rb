# frozen_string_literal: true

# Something that happened that a member is told about, in their bell and by email if they have not turned
# emails off. An event has one notification for each member told. Private messages are not notifications: they
# are in the inbox.
#
# The event's record is what it was about, so that the notifications about the same thing can be grouped:
# "kate, sam and 3 others commented on your tomato planting".
class ApplicationNotifier < Noticed::Event
  deliver_by :email do |config|
    config.mailer = 'NotifierMailer'
    config.method = :new_notification
    config.if = -> { recipient.send_notification_email && recipient.email.present? }
  end

  # The bell on any open page of the member's, so that its number changes without a reload.
  deliver_by :action_cable do |config|
    config.channel = 'NotificationsChannel'
    config.stream = -> { recipient }
    config.message = -> { NotificationsChannel.payload_for(recipient) }
  end

  # Who did it, kept on the event so that the people in a group can be counted. Nobody if they have since left.
  belongs_to :actor, class_name: 'Member', optional: true, inverse_of: false
  before_validation(on: :create) { self.actor ||= acting_member }

  # The kind of notification, as the name of its translations and its icon.
  def kind
    self.class.name.delete_suffix('Notifier').underscore
  end

  # Who did it. Each kind of notification says.
  def acting_member
    raise NotImplementedError, "#{self.class.name} needs to say who did it"
  end

  # What was said, to go in an email.
  def body
    nil
  end

  # Noticed adds the times itself when it saves them all at once, in UTC whatever the database is set to.
  def recipient_attributes_for(recipient)
    super.merge(created_at: Time.current, updated_at: Time.current)
  end

  notification_methods do
    delegate :kind, :actor, :body, to: :event
  end
end

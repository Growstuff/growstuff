# frozen_string_literal: true

module NotificationsHelper
  # "kate", "kate and sam", "kate, sam and 3 others": who did it, as far as it is worth saying.
  def notification_actors(group)
    names = group.actors.map(&:login_name)
    return t('notifications.someone') if names.empty?

    others = group.actor_count - names.size
    return names.to_sentence if others.zero?

    t('notifications.and_others', names: names.join(', '), count: others)
  end

  # "kate and sam commented on your tomato planting".
  def notification_text(group)
    t("notifications.text.#{group.kind}", count: group.actor_count, actors: notification_actors(group),
                                          topic: group.topic&.subject)
  end

  # A few words of what was said, for the notification of one comment or post that mentions the member.
  def notification_excerpt(group)
    return unless group.count == 1

    body = group.latest.body
    return if body.blank?

    truncate(strip_tags(markdownify(body)).squish, length: 140)
  end
end

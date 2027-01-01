# frozen_string_literal: true

module MembersHelper
  # What to call a member who may have deleted their account, or been banned.
  def member_name(member)
    member.discarded? ? t('comments.single.deleted_member') : member.login_name
  end

  # Their name, linked to their profile if they still have one. The address of a profile has their name in it.
  def member_link(member)
    member.discarded? ? member_name(member) : link_to(member_name(member), member)
  end
end

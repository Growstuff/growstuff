# frozen_string_literal: true

FactoryBot.define do
  # A conversation between two members, with a first message from the sender.
  factory :conversation do
    transient do
      sender { association :member }
      recipient { association :member }
      body { 'Hello there' }
    end

    sequence(:subject) { |n| "Conversation #{n}" }
    last_message_at { Time.current }

    after(:build) do |conversation, evaluator|
      conversation.participants.build(member: evaluator.sender, last_read_at: conversation.last_message_at)
      conversation.participants.build(member: evaluator.recipient)
      conversation.messages.build(sender: evaluator.sender, body: evaluator.body, created_at: conversation.last_message_at)
    end
  end

  factory :message do
    conversation
    sender { conversation.members.first }
    sequence(:body) { |n| "Message #{n}" }
  end
end

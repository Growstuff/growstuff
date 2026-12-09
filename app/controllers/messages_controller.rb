# frozen_string_literal: true

# Sending a private message: the first one, in a new conversation, or a reply in one that is there.
class MessagesController < ApplicationController
  respond_to :html, :json
  before_action :authenticate_member!

  helper ConversationsHelper

  def index
    redirect_to conversations_path
  end

  # A message in a conversation is the conversation, at that message.
  def show
    message = Message.find_by(id: params[:id])
    return redirect_to(conversations_path) unless message&.conversation&.participant?(current_member)

    redirect_to conversation_path(message.conversation, anchor: "message-#{message.id}")
  end

  def new
    @recipient = Member.find_by(id: params[:recipient_id])
    return redirect_to(conversations_path) if @recipient.nil? || !can?(:message, @recipient)

    @subject = params[:subject]
    # A message asking about seeds is attached to them, so the reply can find them.
    @seed = Seed.find_by(id: params[:seed_id], owner_id: @recipient.id)
  end

  def create
    if params[:conversation_id].present?
      reply
    else
      start
    end
  end

  private

  def reply
    @conversation = Conversation.for(current_member).find_by(id: params[:conversation_id])
    return head :forbidden unless @conversation

    @message = @conversation.reply(sender: current_member, body: params[:body])
    @message.persisted? ? sent(@conversation) : failed
  end

  def start
    @recipient = Member.find(params[:recipient_id])
    return head :forbidden unless can?(:message, @recipient)

    @subject = params[:subject]
    @seed = Seed.find_by(id: params[:seed_id], owner_id: @recipient.id)
    @conversation = Conversation.start(sender: current_member, recipients: @recipient, subject: @subject, body: params[:body], topic: @seed)
    @message = @conversation.messages.first
    @conversation.persisted? ? sent(@conversation) : failed
  end

  def sent(conversation)
    respond_to do |format|
      format.html { redirect_to conversation_path(conversation) }
      format.json { render json: helpers.message_json(@message, current_member), status: :created }
    end
  end

  def failed
    @body = params[:body]
    conversation_errors = @conversation.errors.reject { |error| error.attribute == :messages }.map(&:full_message)
    @errors = (conversation_errors + @message.errors.full_messages).uniq
    respond_to do |format|
      format.html do
        # A reply that failed goes back to the thread; a first message back to the form it was written in.
        if @conversation.persisted?
          redirect_to conversation_path(@conversation), status: :see_other, flash: { error: @errors.to_sentence }
        else
          flash.now[:error] = @errors.to_sentence
          render :new, status: :unprocessable_content
        end
      end
      format.json { render json: { errors: @errors }, status: :unprocessable_content }
    end
  end
end

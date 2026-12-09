# frozen_string_literal: true

# A member's private messages: their conversations, and each one with what was said in it. The page is a React
# island that asks for the list and for each conversation as JSON.
class ConversationsController < ApplicationController
  PER_PAGE = 30

  respond_to :html, :json
  before_action :authenticate_member!
  before_action :set_box
  before_action :find_conversation, only: %i(show update destroy)

  helper ConversationsHelper

  def index
    @conversations = listed
    respond_to do |format|
      format.html
      format.json { render json: list_json }
    end
  end

  def show
    @participant.mark_read
    respond_to do |format|
      format.html do
        @conversations = listed
        render :index
      end
      format.json { render json: helpers.thread_json(@conversation, current_member) }
    end
  end

  # Put in the trash, or back out of it.
  def update
    ActiveModel::Type::Boolean.new.cast(params[:trashed]) ? @participant.trash : @participant.restore
    respond_to do |format|
      format.html { redirect_to conversations_path(box: params[:box]) }
      format.json { render json: helpers.conversation_json(@conversation.reload, current_member) }
    end
  end

  def destroy
    @participant.trash
    respond_to do |format|
      format.html { redirect_to conversations_path(box: params[:box]) }
      format.json { head :no_content }
    end
  end

  private

  def set_box
    @box = params[:box] == 'trash' ? 'trash' : 'messages'
  end

  # A conversation they are in, even if they have it in the trash: that is how they find it to take it out.
  def find_conversation
    @conversation = Conversation.for(current_member).find_by(id: params[:id])
    @participant = @conversation&.participant_for(current_member)
    return if @conversation

    respond_to do |format|
      format.html { redirect_to conversations_path }
      format.json { head :not_found }
    end
  end

  def listed
    scope = @box == 'trash' ? Conversation.trashed_by(current_member) : Conversation.kept_by(current_member)
    scope.includes(:last_message, participants: :member).newest_first.paginate(page: params[:page], per_page: PER_PAGE)
  end

  def list_json
    { conversations: @conversations.map { |conversation| helpers.conversation_json(conversation, current_member) },
      page: @conversations.current_page, total_pages: @conversations.total_pages,
      unread: current_member.unread_message_count }
  end
end

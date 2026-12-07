# frozen_string_literal: true

class CommentsController < ApplicationController
  before_action :authenticate_member!, except: %i(index)
  load_and_authorize_resource
  respond_to :html, :json
  respond_to :rss, only: :index
  responders :flash

  def index
    @comments = Comment.order(created_at: :desc).paginate(page: params[:page])
    respond_with(@comments)
  end

  def new
    @commentable = find_commentable
    @comment = Comment.new
    if @commentable
      @comments = @commentable.comments
      respond_with(@comments)
    else
      redirect_to(request.referer || root_url,
                  alert: "Can't post a comment on a non-existent commentable")
    end
  end

  def edit
    # TODO: Why does this need a collection of comments?
    @comments = @comment.commentable.comments
    @commentable = @comment.commentable
  end

  def create
    raise ActiveRecord::RecordNotFound, 'Nothing of that kind to comment on' unless commentable_type_known?

    # A day's row is only made along with its first comment, so it goes if the comment can't be saved.
    Comment.transaction do
      @comment = Comment.new(comment_attributes)
      @commentable = @comment.commentable
      @comment.author = current_member
      raise ActiveRecord::Rollback unless @comment.save
    end
    respond_with(@comment, location: commentable_location(@commentable)) do |format|
      format.json { render_json(@comment) }
    end
  end

  def update
    @comment.update(body: comment_params['body'])
    respond_with @comment, location: commentable_location(@comment.commentable)
  end

  def destroy
    @commentable = @comment.commentable
    @comment.destroy
    respond_with(@commentable, location: commentable_location(@commentable))
  end

  private

  # For the feed, which adds the comment to the page itself.
  def render_json(comment)
    if comment.persisted?
      render json: helpers.comment_json(comment), status: :created
    else
      render json: { errors: comment.errors.full_messages }, status: :unprocessable_content
    end
  end

  def commentable_location(commentable)
    return nil unless commentable

    polymorphic_path(commentable, anchor: 'comments')
  end

  # Asked before the type is used to find anything, as a type that is not a class would raise.
  def commentable_type_known?
    Comment::COMMENTABLE_TYPES.include?(params.dig(:comment, :commentable_type))
  end

  # A day is not found here: it is asked for by its key, and only when the comment is made.
  def find_commentable
    type = params.dig(:comment, :commentable_type)
    return unless (Comment::COMMENTABLE_TYPES - %w(DayUpdate)).include?(type)

    model = type.constantize
    id = params[:comment][:commentable_id]
    model.respond_to?(:friendly) ? model.friendly.find(id) : model.find(id)
  end

  # A day is asked for by its key, as it may not have a row yet. The comment was authorised before this,
  # with the key as it came, so no Ability rule can depend on a comment's commentable_id.
  def comment_attributes
    attributes = comment_params
    return attributes unless attributes[:commentable_type] == 'DayUpdate'

    day = DayUpdate.from_key(attributes[:commentable_id])
    raise ActiveRecord::RecordNotFound, 'Nothing to comment on that day' unless day.worth_commenting_on?

    attributes.merge(commentable_id: day.id)
  end

  def comment_params
    params.require(:comment).permit(:body, :commentable_id, :commentable_type)
  end
end

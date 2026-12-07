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
    @comment = Comment.new(comment_params)
    @commentable = @comment.commentable
    @comment.author = current_member
    @comment.save
    respond_with @comment, location: commentable_location(@commentable)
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

  def commentable_location(commentable)
    return nil unless commentable

    polymorphic_path(commentable, anchor: 'comments')
  end

  def find_commentable
    return unless params[:comment]

    case params[:comment][:commentable_type]
    when 'Photo'
      Photo.find(params[:comment][:commentable_id])
    when 'Post'
      Post.find(params[:comment][:commentable_id])
    when 'Planting'
      Planting.friendly.find(params[:comment][:commentable_id])
    when 'Harvest'
      Harvest.friendly.find(params[:comment][:commentable_id])
    when 'Seed'
      Seed.friendly.find(params[:comment][:commentable_id])
    when 'Job'
      Job.friendly.find(params[:comment][:commentable_id])
    when 'Observation'
      Observation.find(params[:comment][:commentable_id])
    end
  end

  def comment_params
    params.require(:comment).permit(:body, :commentable_id, :commentable_type)
  end
end

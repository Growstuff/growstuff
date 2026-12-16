# frozen_string_literal: true

require 'rails_helper'

describe CommentsController do
  subject { response }

  let(:member) { create(:member) }

  before do
    sign_in member
    controller.stub(:current_member) { member }
  end

  def valid_attributes
    @post = create(:post)
    { post_id: @post.id, body: "some text" }
  end

  describe "GET RSS feed" do
    let!(:first_comment) { create(:comment, created_at: 10.days.ago) }
    let!(:last_comment) { create(:comment, created_at: 4.minutes.ago) }

    describe "returns an RSS feed" do
      before { get :index, format: "rss" }

      it { is_expected.to be_successful }
      it { is_expected.to render_template("comments/index") }
      it { expect(response.content_type).to eq("application/rss+xml; charset=utf-8") }
      it { expect(assigns(:comments)).to eq([last_comment, first_comment]) }
    end
  end

  describe "GET new" do
    let(:post) { create(:post) }
    let(:planting) { create(:planting) }

    describe "with valid post params" do
      before do
        get :new, params: {
          comment: { commentable_id: post.id, commentable_type: "Post" }
        }
      end

      let(:old_comment) { create(:comment, commentable: post) }

      it "picks up post from params" do
        expect(assigns(:commentable)).to eq(post)
      end

      it "assigns the old comments as @comments" do
        expect(assigns(:comments)).to eq [old_comment]
      end
    end

    describe "with valid planting params" do
      let!(:old_comment) { create(:comment, commentable: planting) }

      before do
        get :new, params: {
          comment: { commentable_id: planting.to_param, commentable_type: "Planting" }
        }
      end

      it "picks up planting from params" do
        expect(assigns(:commentable)).to eq(planting)
      end

      it "assigns the old comments as @comments" do
        expect(assigns(:comments)).to eq [old_comment]
      end
    end

    describe "with valid harvest params" do
      let(:harvest) { create(:harvest) }
      let!(:old_comment) { create(:comment, commentable: harvest) }

      before do
        get :new, params: {
          comment: { commentable_id: harvest.to_param, commentable_type: "Harvest" }
        }
      end

      it "picks up harvest from params" do
        expect(assigns(:commentable)).to eq(harvest)
      end

      it "assigns the old comments as @comments" do
        expect(assigns(:comments)).to eq [old_comment]
      end
    end

    %i(seed job observation).each do |kind|
      describe "with valid #{kind} params" do
        let(:commentable) { create(kind) }

        before do
          get :new, params: { comment: { commentable_id: commentable.to_param, commentable_type: commentable.class.name } }
        end

        it "picks up the #{kind} from params" do
          expect(assigns(:commentable)).to eq(commentable)
        end
      end
    end

    it "dies if no post specified" do
      get :new
      expect(response).not_to be_successful
    end
  end

  describe 'POST create as JSON' do
    let(:planting) { create(:planting) }
    let(:params) { { comment: { body: 'Lovely *tomatoes*', commentable_id: planting.id, commentable_type: 'Planting' } } }

    context 'with a comment' do
      before { post :create, params:, format: :json }

      it 'is created' do
        expect(response).to have_http_status(:created)
      end

      it 'is by the member' do
        expect(Comment.last.author).to eq member
      end

      it 'says who, with the body as HTML' do
        expect(response.parsed_body).to include('author' => member.login_name, 'body_html' => include('<em>tomatoes</em>'))
      end
    end

    context 'when it cannot be saved' do
      before do
        planting.owner.blocks.create!(blocked: member)
        post :create, params:, format: :json
      end

      it 'is refused' do
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'says why' do
        expect(response.parsed_body['errors']).to be_present
      end
    end
  end

  describe 'POST create on a kind of thing that cannot be commented on' do
    it 'is not found' do
      post :create, params: { comment: { body: 'Hello', commentable_id: 1, commentable_type: 'Nope' } }, format: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST create as JSON on a day' do
    let(:owner) { create(:member) }
    let(:day) { Date.new(2026, 10, 12) }
    let(:key) { DayUpdate.key(owner.id, day) }
    let(:params) { { comment: { body: 'What a day', commentable_id: key, commentable_type: 'DayUpdate' } } }

    context 'when they did something that day' do
      before { create(:planting, owner:, planted_at: day) }

      it 'makes the day\'s row' do
        expect { post :create, params:, format: :json }.to change(DayUpdate, :count).by(1)
      end

      it 'puts the comment on it' do
        post :create, params:, format: :json
        expect(Comment.last.commentable).to eq DayUpdate.last
      end

      it 'puts a second comment on the same row' do
        post :create, params:, format: :json
        expect { post :create, params:, format: :json }.not_to change(DayUpdate, :count)
      end
    end

    context 'when it cannot be saved' do
      before do
        create(:planting, owner:, planted_at: day)
        owner.blocks.create!(blocked: member)
      end

      it 'makes no row for the day' do
        expect { post :create, params:, format: :json }.not_to change(DayUpdate, :count)
      end
    end

    context 'when they did nothing that day' do
      it 'is not found' do
        post :create, params:, format: :json
        expect(response).to have_http_status(:not_found)
      end

      it 'makes no row for the day' do
        expect { post :create, params:, format: :json }.not_to change(DayUpdate, :count)
      end
    end
  end

  describe "GET edit" do
    let(:post) { create(:post) }

    before { get :edit, params: { id: comment.to_param } }

    describe "my comment" do
      let!(:comment)     { create(:comment, author: member, commentable: post) }
      let!(:old_comment) { create(:comment, commentable: post, created_at: Time.zone.yesterday) }

      it "assigns previous comments as @comments" do
        expect(assigns(:comments)).to eq([comment, old_comment])
      end
    end

    describe "not my comment" do
      let(:comment) { create(:comment, commentable: post) }

      it { expect(response).not_to be_successful }
    end
  end

  describe "POST create" do
    let(:planting) { create(:planting) }

    it "creates a comment on a planting" do
      expect do
        post :create, params: {
          comment: {
            commentable_id: planting.id,
            commentable_type: "Planting",
            body: "Great planting!"
          }
        }
      end.to change(Comment, :count).by(1)

      expect(response).to redirect_to(planting_path(planting, anchor: 'comments'))
      expect(Comment.last.commentable).to eq(planting)
    end

    it "creates a comment on a harvest" do
      harvest = create(:harvest)
      expect do
        post :create, params: {
          comment: {
            commentable_id: harvest.id,
            commentable_type: "Harvest",
            body: "Great harvest!"
          }
        }
      end.to change(Comment, :count).by(1)

      expect(response).to redirect_to(harvest_path(harvest, anchor: 'comments'))
      expect(Comment.last.commentable).to eq(harvest)
    end
  end

  describe "PUT update" do
    before { put :update, params: { id: comment.to_param, comment: valid_attributes } }

    describe "my comment" do
      let(:comment) { create(:comment, author: member) }

      it "redirects to the comment's post" do
        expect(response).to redirect_to(post_path(comment.commentable, anchor: 'comments'))
      end
    end

    describe "not my comment" do
      let(:comment) { create(:comment) }

      it { expect(response).not_to be_successful }
    end

    describe "attempting to change post_id" do
      let(:post)             { create(:post, subject: 'our post')           }
      let(:other_post)       { create(:post, subject: 'the other post')     }
      let(:valid_attributes) { { commentable_type: "Post", commentable_id: other_post.id, body: "kōrero" } }
      let(:comment)          { create(:comment, author: member, commentable: post) }

      it "does not change post_id" do
        comment.reload
        expect(comment.commentable_id).to eq(post.id)
      end
    end
  end

  describe "DELETE destroy" do
    before { delete :destroy, params: { id: comment.to_param } }

    describe "my comment" do
      let(:comment) { create(:comment, author: member) }

      it "redirects to the post the comment was on" do
        expect(response).to redirect_to(post_path(comment.commentable, anchor: 'comments'))
      end
    end

    describe "not my comment" do
      let(:comment) { create(:comment) }

      it { expect(response).not_to be_successful }
    end
  end
end

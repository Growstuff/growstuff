# frozen_string_literal: true

# A member's year in the garden. Anyone who can see their profile can see it.
class YearSummariesController < ApplicationController
  before_action :authenticate_member!, only: :dismiss

  def show
    @member = Member.confirmed.kept.find_by!(slug: params[:member_slug])
    @summary = @member.year_summaries.find_by!(edition: YearSummary.edition_from_param(params[:edition]))
    @summary.dismiss! if current_member == @member
  end

  def dismiss
    raise ActiveRecord::RecordNotFound unless current_member.slug == params[:member_slug]

    current_member.year_summaries.find_by!(edition: YearSummary.edition_from_param(params[:edition])).dismiss!
    redirect_back_or_to root_path
  end
end

# frozen_string_literal: true

require 'rails_helper'

# Observations and jobs have no page of their own, so a link to one goes to where it is shown.
describe 'paths to things that can be commented on', type: :request do
  it 'takes an observation to its place on the planting' do
    observation = create(:observation)
    get polymorphic_path(observation)
    expect(response).to redirect_to(planting_path(observation.planting, anchor: "observation-#{observation.id}"))
  end

  it 'takes a job to its owner\'s jobs' do
    job = create(:job)
    get polymorphic_path(job)
    expect(response).to redirect_to(member_jobs_path(job.owner))
  end
end

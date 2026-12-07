# frozen_string_literal: true

require 'rails_helper'

describe JobsController do
  it 'has no page for a single job' do
    expect(get: '/jobs/water-the-beans').not_to be_routable
  end

  it 'routes the new job page to new, not to a job named new' do
    expect(get: '/jobs/new').to route_to(controller: 'jobs', action: 'new')
  end

  it 'has no page for a single job under a member' do
    expect(get: '/members/shiny/jobs/water-the-beans').not_to be_routable
  end
end

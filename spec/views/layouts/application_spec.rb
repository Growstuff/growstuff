# frozen_string_literal: true

require 'rails_helper'

describe 'layouts/application.html.haml', type: "view" do
  before do
    controller.stub(:current_user) { nil }
  end

  it 'includes the analytics code' do
    allow(Rails.configuration.x).to receive(:clicky_site_id).and_return(123)
    render
    assert_select 'script', text: /clicky\.init\(123\)/
  end

  it 'leaves out the analytics code when there is no site to count for' do
    render
    assert_select 'script', text: /clicky/, count: 0
  end
end

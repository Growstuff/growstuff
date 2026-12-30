# frozen_string_literal: true

require 'rails_helper'

describe 'Copying a job' do
  let(:member) { create(:member) }
  let(:gardens) { create_list(:garden, 2, owner: member) }
  let(:plantings) { gardens.map { |garden| create(:planting, owner: member, garden:) } }
  let(:references) { (gardens + plantings).map { |target| { 'type' => target.class.name, 'id' => target.id.to_s } } }
  let(:job) { create(:job, owner: member, garden: gardens.first, jobbable: plantings.first, mentions: references) }

  before { sign_in member }

  it 'carries all references through the copy form into the new job' do
    job
    get member_jobs_path(member)
    copy_link = Capybara.string(response.body).find(".notepad-job[data-id='#{job.id}'] a[href*='/jobs/new']")
    get copy_link[:href]
    fields = Capybara.string(response.body).all('input[type=hidden][name^="job[mentions]"]', visible: :all)
    params = Rack::Utils.parse_nested_query(fields.map { |field| URI.encode_www_form([[field[:name], field[:value]]]) }.join('&'))
    params['job']['name'] = 'Copied job'
    post jobs_path, params: params

    expect(member.jobs.find_by!(name: 'Copied job').mention_targets).to contain_exactly(*(gardens + plantings))
  end
end

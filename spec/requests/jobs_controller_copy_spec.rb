# frozen_string_literal: true

require 'rails_helper'

describe JobsController do
  let(:member) { create(:member) }
  let(:gardens) { create_list(:garden, 2, owner: member) }
  let(:plantings) { gardens.map { |garden| create(:planting, owner: member, garden:) } }
  let(:references) { (gardens + plantings).map { |target| { 'type' => target.class.name, 'id' => target.id.to_s } } }
  let(:job) { create(:job, owner: member, garden: gardens.first, jobbable: plantings.first, mentions: references) }

  before { sign_in member }

  def copy_form_params(source)
    get member_jobs_path(member)
    copy_link = Capybara.string(response.body).find(".notepad-job[data-id='#{source.id}'] a[href*='/jobs/new']")
    get copy_link[:href]
    fields = Capybara.string(response.body).all('input[type=hidden][name^="job["], input[type=radio][checked]', visible: :all)
    Rack::Utils.parse_nested_query(fields.map { |field| URI.encode_www_form([[field[:name], field[:value]]]) }.join('&'))
  end

  it 'carries all references through the copy form into the new job' do
    params = copy_form_params(job)
    params['job']['name'] = 'Copied job'
    post jobs_path, params: params

    expect(member.jobs.find_by!(name: 'Copied job').mention_targets).to match_array(gardens + plantings)
  end

  it 'replaces changed copy links while preserving additional mentions' do
    params = copy_form_params(job)
    replacement_garden = create(:garden, owner: member)
    replacement_planting = create(:planting, owner: member, garden: replacement_garden)
    params['job'].merge!('name' => 'Changed copy', 'garden_id' => replacement_garden.id,
                         'planting_id' => replacement_planting.id)
    post jobs_path, params: params

    expect(member.jobs.find_by!(name: 'Changed copy').mention_targets)
      .to contain_exactly(replacement_garden, replacement_planting, gardens.last, plantings.last)
  end

  context 'with a legacy job in a shared garden' do
    let(:garden) { create(:garden) }
    let(:job) { create(:job, owner: garden.owner, garden:) }

    before { create(:garden_collaborator, garden:, member:) }

    it 'saves the copy with its shared garden mention' do
      params = copy_form_params(job)
      params['job'].merge!('name' => 'Shared copy', 'garden_id' => garden.id)
      post jobs_path, params: params

      expect(member.jobs.find_by!(name: 'Shared copy').mention_targets).to eq [garden]
    end
  end
end

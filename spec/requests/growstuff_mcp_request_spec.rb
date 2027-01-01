# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GrowstuffMcp do
  let(:member) { create(:member) }
  let(:token) do
    member.regenerate_api_token
    member.api_token.token
  end
  let(:headers) do
    { 'Content-Type' => 'application/json', 'Accept' => 'application/json, text/event-stream',
      'Authorization' => "Bearer #{token}" }
  end

  def rpc(method, params = {}, as: headers)
    post '/mcp', params: { jsonrpc: '2.0', id: 1, method: method, params: params }.to_json, headers: as
    response.parsed_body if response.body.present?
  end

  # A tool's answer: the JSON it sent back, or its error message.
  def call_tool(name, arguments = {})
    result = rpc('tools/call', { name: name, arguments: arguments })['result']
    text = result['content'].first['text']
    result['isError'] ? text : JSON.parse(text)
  end

  describe 'signing in' do
    context 'without a token' do
      before { rpc('tools/list', as: headers.except('Authorization')) }

      it 'is refused' do
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'with an unknown token' do
      before { rpc('tools/list', as: headers.merge('Authorization' => 'Bearer nope')) }

      it 'is refused' do
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with an admin's token" do
      let(:member) { create(:admin_member) }

      it 'is refused' do
        rpc('tools/list')
        expect(response).to have_http_status(:unauthorized)
      end

      it 'changes nothing' do
        expect { rpc('tools/call', { name: 'add_job', arguments: { name: 'Sow woad' } }) }.not_to change(Job, :count)
      end

      it 'says why' do
        rpc('tools/list')
        expect(response.headers['WWW-Authenticate']).to include('Admins')
      end
    end

    context 'when the member becomes an admin after making the token' do
      before do
        token
        member.roles << create(:admin)
        rpc('tools/list')
      end

      it 'is refused' do
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'with a banned member\'s token' do
      before do
        token
        member.discard
        rpc('tools/list')
      end

      it 'is refused' do
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'a token from connecting with OAuth' do
    let(:access_token) { create(:oauth_access_token, resource_owner_id: member.id, scopes: scopes) }
    let(:scopes) { 'mcp:read mcp:write' }
    let(:token) { access_token.plaintext_token }

    it 'can change things' do
      expect(call_tool('add_job', name: 'Sow woad')).to include('name' => 'Sow woad')
    end

    context 'when it only allows reading' do
      let(:scopes) { 'mcp:read' }

      it 'can read' do
        expect(call_tool('list_jobs')).to eq []
      end

      it "can't change anything" do
        expect { call_tool('add_job', name: 'Sow woad') }.not_to change(Job, :count)
      end
    end

    context 'when it has expired' do
      let(:access_token) { create(:oauth_access_token, resource_owner_id: member.id, created_at: 2.hours.ago) }

      it 'is refused' do
        rpc('tools/list')
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when it was revoked' do
      it 'is refused' do
        access_token.revoke
        rpc('tools/list')
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when the member has been banned' do
      it 'is refused' do
        token
        member.ban!
        rpc('tools/list')
        expect(response).to have_http_status(:unauthorized)
      end

      it 'stays ended if the ban is lifted' do
        token
        member.ban!
        member.undiscard
        rpc('tools/list')
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when the member is an admin' do
      let(:member) { create(:admin_member) }

      it 'is refused' do
        rpc('tools/list')
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when used on the v1 API' do
      it 'is refused' do
        job = { data: { type: 'jobs', attributes: { name: 'Sow woad' } } }
        post '/api/v1/jobs', params: job.to_json, headers: headers.merge('Content-Type' => 'application/vnd.api+json')
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'the host it is called on' do
    it 'can leave out the www' do
      rpc('tools/list', as: headers.merge('Host' => 'example.com'))
      expect(response).to have_http_status(:ok)
    end

    it "can't be another site's" do
      rpc('tools/list', as: headers.merge('Host' => 'elsewhere.example'))
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'an argument the tool does not list' do
    it 'is refused by name' do
      expect(call_tool('find_crops', name: 'woad', colour: 'blue')).to include('colour')
    end

    it 'is not saved' do
      expect { call_tool('add_seed', crop_id: create(:crop).id, tradable_to: 'locally') }.not_to change(Seed, :count)
    end
  end

  describe 'initialize' do
    subject do
      rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'spec', version: '1' } })
    end

    it 'names the server' do
      expect(subject.dig('result', 'serverInfo', 'name')).to eq 'growstuff'
    end
  end

  describe 'tools/list' do
    subject { rpc('tools/list').dig('result', 'tools').pluck('name') }

    it 'lists the tools' do
      expect(subject).to contain_exactly('find_crops', 'list_gardens', 'list_plantings', 'list_jobs', 'add_job',
                                         'update_job', 'list_seeds', 'add_seed', 'add_harvest', 'add_observation',
                                         'finish_planting')
    end
  end

  describe 'find_crops' do
    subject { call_tool('find_crops', name: 'woad') }

    let!(:woad) { create(:crop, name: 'woad') }

    before { create(:crop, name: 'tomato') }

    it 'finds the crop by name' do
      expect(subject.pluck('id')).to eq [woad.id]
    end
  end

  describe 'list_gardens' do
    subject { call_tool('list_gardens') }

    let!(:garden) { create(:garden, owner: member) }

    before do
      create(:garden, owner: member, active: false)
      create(:garden)
    end

    it "lists the member's active gardens" do
      expect(subject.pluck('id')).to include(garden.id).and(have_attributes(size: member.gardens.active.count))
    end
  end

  describe 'list_plantings' do
    subject { call_tool('list_plantings') }

    let(:garden) { create(:garden, owner: member) }
    let!(:planting) { create(:planting, garden: garden, owner: member) }

    before do
      create(:finished_planting, garden: garden, owner: member)
      create(:planting)
    end

    it "lists what is growing in the member's gardens" do
      expect(subject.pluck('id')).to eq [planting.id]
    end

    context 'with a garden they collaborate on' do
      let!(:shared) { create(:planting) }

      before { create(:garden_collaborator, garden: shared.garden, member: member) }

      it 'lists what is growing there too' do
        expect(subject.pluck('id')).to contain_exactly(planting.id, shared.id)
      end
    end

    context 'with garden_id' do
      subject { call_tool('list_plantings', garden_id: create(:garden, owner: member).id) }

      it 'leaves out other gardens' do
        expect(subject).to be_empty
      end
    end
  end

  describe 'list_jobs' do
    subject { call_tool('list_jobs') }

    let!(:job) { create(:job, owner: member, due_date: Date.new(2027, 1, 5)) }

    before do
      create(:job, owner: member, finished: true)
      create(:job)
    end

    it "lists the member's open jobs" do
      expect(subject.pluck('id')).to eq [job.id]
    end

    context 'with include_finished' do
      subject { call_tool('list_jobs', include_finished: true) }

      it 'lists finished jobs too' do
        expect(subject.size).to eq 2
      end
    end

    context 'with due_before' do
      subject { call_tool('list_jobs', due_before: '2027-01-04') }

      it 'leaves out jobs due later' do
        expect(subject).to be_empty
      end
    end

    context 'with more than a page of jobs' do
      let!(:later) { create(:job, owner: member, due_date: Date.new(2027, 1, 6)) }

      before { stub_const('GrowstuffMcp::Tool::PAGE_SIZE', 1) }

      it 'says there are more' do
        content = rpc('tools/call', { name: 'list_jobs', arguments: {} }).dig('result', 'content')
        expect(content.last['text']).to include('page 1 of 2')
      end

      it 'lists the rest on the next page' do
        expect(call_tool('list_jobs', page: 2).pluck('id')).to eq [later.id]
      end
    end
  end

  describe 'add_job' do
    subject(:added) { call_tool('add_job', arguments) }

    let(:garden) { create(:garden, owner: member) }
    let(:crop) { create(:crop) }
    let(:arguments) do
      { name: 'Sow woad', due_date: '2027-03-01', garden_id: garden.id, about_type: 'Crop', about_id: crop.id,
        action: 'plant' }
    end

    it 'adds the job for the member' do
      expect(Job.find(added['id'])).to have_attributes(owner: member, name: 'Sow woad', garden: garden,
                                                       jobbable: crop, due_date: Date.new(2027, 3, 1))
    end

    context 'when it is about a planting' do
      let(:planting) { create(:planting, garden: garden, owner: member) }
      let(:arguments) { { name: 'Thin the woad', about_type: 'Planting', about_id: planting.id } }

      it 'links the job to the planting' do
        expect(Job.find(added['id']).jobbable).to eq planting
      end
    end

    context 'when it is about an animal' do
      let(:arguments) { { name: 'Feed the hens', about_type: 'DomesticatedAnimal', about_id: 1 } }

      it 'is refused' do
        expect(added).to include('about_type')
      end
    end

    context "with someone else's garden" do
      let(:garden) { create(:garden) }

      it 'is refused' do
        expect(added).to eq "You can't change that."
      end
    end

    context 'without a name' do
      let(:arguments) { { name: '' } }

      it 'says what is wrong' do
        expect(added).to include('Name')
      end
    end
  end

  describe 'update_job' do
    let(:job) { create(:job, owner: member, finished: false, due_date: Date.new(2027, 1, 5)) }

    context 'when marking it done' do
      before { call_tool('update_job', id: job.id, finished: true) }

      it 'finishes the job' do
        expect(job.reload.finished).to be true
      end
    end

    context 'when rescheduling it' do
      before { call_tool('update_job', id: job.id, due_date: '2027-01-12') }

      it 'moves the due date' do
        expect(job.reload.due_date).to eq Date.new(2027, 1, 12)
      end
    end

    context 'when clearing its date' do
      before { call_tool('update_job', id: job.id, due_date: nil) }

      it 'leaves it with no due date' do
        expect(job.reload.due_date).to be_nil
      end
    end

    context "with someone else's job" do
      subject { call_tool('update_job', id: other.id, finished: true) }

      let(:other) { create(:job, finished: false) }

      it 'is refused' do
        expect(subject).to eq "You can't change that."
      end
    end

    context 'with a job that does not exist' do
      subject { call_tool('update_job', id: 0, finished: true) }

      it 'says so' do
        expect(subject).to match(/not found|Couldn't find/i)
      end
    end
  end

  describe 'list_seeds' do
    subject { call_tool('list_seeds') }

    let!(:seed) { create(:seed, owner: member) }

    before do
      create(:seed, owner: member, finished: true)
      create(:seed)
    end

    it "lists the member's seeds that aren't used up" do
      expect(subject.pluck('id')).to eq [seed.id]
    end
  end

  describe 'add_seed' do
    subject(:added) { call_tool('add_seed', arguments) }

    let(:crop) { create(:crop, name: 'weld') }
    let(:arguments) do
      { crop_id: crop.id, variety: 'Dyer\'s weld', source: 'seed catalogue', brand: 'Koanga', quantity: 100 }
    end

    it 'records the packet for the member' do
      expect(Seed.find(added['id'])).to have_attributes(owner: member, crop: crop, variety: "Dyer's weld",
                                                        source: 'seed catalogue', brand: 'Koanga', quantity: 100)
    end

    context 'with a crop that does not exist' do
      let(:arguments) { { crop_id: 0 } }

      it 'says so' do
        expect(added).to include("Couldn't find Crop")
      end
    end
  end

  describe 'add_harvest' do
    subject(:added) { call_tool('add_harvest', arguments) }

    let(:garden) { create(:garden, owner: member) }
    let(:planting) { create(:planting, garden: garden, owner: member, planted_at: Date.new(2026, 10, 1)) }
    let(:arguments) { { planting_id: planting.id, harvested_at: '2026-12-30', plant_part: 'Root' } }
    let!(:root) { create(:plant_part, name: 'root') }

    it 'records it for the member, with the crop of the planting' do
      expect(Harvest.find(added['id'])).to have_attributes(owner: member, planting: planting, crop: planting.crop,
                                                           plant_part: root, harvested_at: Date.new(2026, 12, 30))
    end

    it "updates the planting's days to a first harvest" do
      added
      expect(planting.reload.days_to_first_harvest).to eq 90
    end

    context 'with how much was picked' do
      let(:arguments) { super().merge(quantity: 2, unit: 'bunch', weight_quantity: 1.5, weight_unit: 'kg') }

      it 'records the amounts' do
        expect(Harvest.find(added['id'])).to have_attributes(quantity: 2, unit: 'bunch', weight_quantity: 1.5,
                                                             weight_unit: 'kg', si_weight: 1.5)
      end
    end

    context 'with a weight but no unit' do
      let(:arguments) { super().merge(weight_quantity: 1.5) }

      it 'asks for both' do
        expect(added).to include('weight_unit')
      end
    end

    context 'with a crop and no planting' do
      let(:crop) { create(:crop) }
      let(:arguments) { { crop_id: crop.id, harvested_at: '2026-12-30', plant_part: 'root' } }

      it 'records it for the crop' do
        expect(Harvest.find(added['id'])).to have_attributes(crop: crop, planting: nil)
      end
    end

    context 'with neither a crop nor a planting' do
      let(:arguments) { super().except(:planting_id) }

      it 'asks for one' do
        expect(added).to include('planting_id or crop_id')
      end
    end

    context 'with a part of the plant we don\'t have' do
      let(:arguments) { super().merge(plant_part: 'whiskers') }

      it 'lists the ones we do' do
        expect(added).to include('root')
      end
    end

    context 'with a planting that does not exist' do
      let(:arguments) { super().merge(planting_id: 0) }

      it 'says so' do
        expect(added).to include("Couldn't find Planting")
      end
    end

    context 'with a day before it was planted' do
      let(:arguments) { super().merge(harvested_at: '2026-09-01') }

      it 'records nothing' do
        expect { added }.not_to change(Harvest, :count)
      end
    end

    context "with someone else's planting" do
      let(:planting) { create(:planting, planted_at: Date.new(2026, 10, 1)) }

      it 'records nothing' do
        expect { added }.not_to change(Harvest, :count)
      end

      context 'when they share the garden' do
        before { create(:garden_collaborator, garden: planting.garden, member: member) }

        it 'records it for the member' do
          expect(Harvest.find(added['id'])).to have_attributes(owner: member, planting: planting)
        end
      end
    end
  end

  describe 'add_observation' do
    subject(:added) { call_tool('add_observation', arguments) }

    let(:garden) { create(:garden, owner: member) }
    let(:planting) { create(:planting, garden: garden, owner: member) }
    let(:arguments) do
      { planting_id: planting.id, kind: 'flowering', observed_at: '2026-12-30T12:00:00+13:00', description: 'First flowers' }
    end

    it 'records it for the member' do
      expect(Observation.find(added['id'])).to have_attributes(author: member, planting: planting, kind: 'flowering',
                                                               observed_at: Time.utc(2026, 12, 29, 23), description: 'First flowers')
    end

    context 'with only a planting and a note' do
      let(:arguments) { { planting_id: planting.id, description: 'Looking good' } }

      it 'has no kind' do
        expect(Observation.find(added['id']).kind).to be_nil
      end

      it 'is dated now' do
        expect(Observation.find(added['id']).observed_at).to be_within(1.minute).of(Time.current)
      end
    end

    context 'with a kind we don\'t have' do
      let(:arguments) { super().merge(kind: 'singing') }

      it 'is refused' do
        expect(added).to include('kind')
      end
    end

    context 'with a time in the future' do
      let(:arguments) { super().merge(observed_at: 1.hour.from_now.iso8601) }

      it 'records nothing' do
        expect { added }.not_to change(Observation, :count)
      end

      it 'says what is wrong' do
        expect(added).to include(I18n.t('activerecord.errors.messages.not_in_future'))
      end
    end

    context 'with a day and no UTC offset' do
      let(:arguments) { super().merge(observed_at: '2026-12-30') }

      it 'is refused' do
        expect(added).to include('observed_at')
      end
    end

    context 'with a planting that does not exist' do
      let(:arguments) { super().merge(planting_id: 0) }

      it 'says so' do
        expect(added).to include("Couldn't find Planting")
      end
    end

    context "with someone else's planting" do
      let(:planting) { create(:planting) }

      it 'is refused' do
        expect(added).to eq "You can't change that."
      end

      it 'records nothing' do
        expect { added }.not_to change(Observation, :count)
      end

      context 'when they share the garden' do
        before { create(:garden_collaborator, garden: planting.garden, member: member) }

        it 'records it for the member' do
          expect(Observation.find(added['id'])).to have_attributes(author: member, planting: planting)
        end
      end
    end
  end

  describe 'finish_planting' do
    subject(:finished) { call_tool('finish_planting', planting_id: planting.id, finished_at: finished_at) }

    let(:garden) { create(:garden, owner: member) }
    let(:planting) { create(:planting, garden: garden, owner: member, planted_at: Date.new(2026, 10, 1)) }
    let(:finished_at) { '2026-12-30' }

    it 'finishes the planting on that day' do
      finished
      expect(planting.reload).to have_attributes(finished: true, finished_at: Date.new(2026, 12, 30))
    end

    it 'describes the finished planting' do
      expect(finished).to include('id' => planting.id, 'finished' => true, 'finished_at' => '2026-12-30')
    end

    it "updates how long the planting's crop usually grows for" do
      finished
      expect(planting.crop.reload.median_lifespan).to eq 90
    end

    context 'with a day before it was planted' do
      let(:finished_at) { '2026-09-01' }

      it 'leaves it growing' do
        finished
        expect(planting.reload.finished).to be false
      end
    end

    context 'when it has failed' do
      let(:planting) { create(:planting, garden: garden, owner: member, planted_at: Date.new(2026, 10, 1), failed: true) }

      it 'leaves it as failed' do
        finished
        expect(planting.reload).to have_attributes(finished: false, failed: true)
      end
    end

    context "with someone else's planting" do
      let(:planting) { create(:planting, planted_at: Date.new(2026, 10, 1)) }

      it 'is refused' do
        expect(finished).to eq "You can't change that."
      end

      it 'leaves it growing' do
        finished
        expect(planting.reload.finished).to be false
      end

      context 'when they share the garden' do
        before { create(:garden_collaborator, garden: planting.garden, member: member) }

        it 'finishes it' do
          finished
          expect(planting.reload.finished).to be true
        end
      end
    end
  end
end

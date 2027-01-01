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
      expect(subject).to contain_exactly('find_crops', 'list_gardens', 'list_jobs', 'add_job', 'update_job',
                                         'list_seeds', 'add_seed')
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
end

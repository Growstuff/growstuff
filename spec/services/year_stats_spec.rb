# frozen_string_literal: true

require 'rails_helper'

describe YearStats do
  include ActiveSupport::Testing::TimeHelpers

  subject(:stats) { described_class.new(member, period) }

  let(:period) { Date.new(2025, 1, 1)..Date.new(2025, 12, 31) }
  let(:member) { create(:member, created_at: Time.zone.local(2020, 1, 1)) }
  let(:garden) { member.gardens.first }
  let(:tomato) { create(:tomato) }
  let(:maize) { create(:maize) }
  let(:in_period) { Time.zone.local(2025, 6, 1, 12) }

  def plant(crop, on, **attributes)
    create(:planting, owner: member, garden:, crop:, planted_at: on, **attributes)
  end

  def harvest(planting, on, **attributes)
    create(:harvest, owner: member, planting:, crop: planting.crop, harvested_at: on, **attributes)
  end

  describe '#big_numbers' do
    before do
      tomatoes = plant(tomato, Date.new(2025, 3, 1))
      plant(maize, Date.new(2025, 4, 1))
      plant(maize, Date.new(2024, 4, 1))
      harvest(tomatoes, Date.new(2025, 5, 1), weight_quantity: 1.5, weight_unit: 'kg')
      harvest(tomatoes, Date.new(2025, 5, 8), weight_quantity: 500, weight_unit: 'oz')
      create(:photo, owner: member, created_at: in_period)
      create(:follow, followed: member, created_at: in_period)
    end

    it 'counts the plantings in the period' do
      expect(stats.big_numbers[:plantings]).to eq 2
    end

    it 'counts the harvests in the period' do
      expect(stats.big_numbers[:harvests]).to eq 2
    end

    it 'counts the distinct crops planted or harvested' do
      expect(stats.big_numbers[:crops]).to eq 2
    end

    it 'adds up the weighed harvests in kilograms' do
      expect(stats.big_numbers[:harvest_kg]).to eq 15.7
    end

    it 'counts the photos' do
      expect(stats.big_numbers[:photos]).to eq 1
    end

    it 'counts the jobs done' do
      travel_to(in_period) { create(:job, owner: member, finished: true) }
      expect(stats.big_numbers[:jobs_done]).to eq 1
    end

    it 'counts the observations' do
      create(:observation, planting: member.plantings.first, observed_at: in_period)
      expect(stats.big_numbers[:observations]).to eq 1
    end

    it 'counts the new followers' do
      expect(stats.big_numbers[:new_followers]).to eq 1
    end

    it 'leaves out a planting split off by a partial transplant' do
      plant(maize, Date.new(2025, 4, 1), source_planting: member.plantings.last)
      expect(stats.big_numbers[:plantings]).to eq 2
    end
  end

  describe '#top_crop' do
    let(:brandywine) { create(:crop, name: 'brandywine tomato', parent: tomato) }

    before do
      plant(tomato, Date.new(2025, 3, 1), variety: 'Moneymaker')
      tomatoes = plant(brandywine, Date.new(2025, 3, 2))
      plant(maize, Date.new(2025, 3, 3))
      harvest(tomatoes, Date.new(2025, 7, 4))
    end

    it 'is the crop with the most plantings and harvests, its varieties included' do
      expect(stats.top_crop.slice(:name, :plantings, :harvests)).to eq(name: 'tomato', plantings: 2, harvests: 1)
    end

    it 'counts the varieties planted' do
      expect(stats.top_crop[:varieties]).to eq 2
    end

    it 'has the date of the first harvest' do
      expect(stats.top_crop[:first_harvest_on]).to eq Date.new(2025, 7, 4)
    end

    it 'has the date it first flowered' do
      create(:observation, planting: member.plantings.first, kind: 'flowering', observed_at: Time.zone.local(2025, 6, 2))
      expect(stats.top_crop[:first_flowered_on]).to eq Date.new(2025, 6, 2)
    end

    it 'has the date one planted before the period flowered' do
      create(:observation, planting: plant(tomato, Date.new(2024, 3, 1)), kind: 'flowering', observed_at: Time.zone.local(2025, 5, 2))
      expect(stats.top_crop[:first_flowered_on]).to eq Date.new(2025, 5, 2)
    end
  end

  describe '#new_crops' do
    before do
      plant(tomato, Date.new(2023, 3, 1))
      plant(tomato, Date.new(2025, 3, 1))
      plant(maize, Date.new(2025, 3, 1))
    end

    it 'lists the crops never planted before the period' do
      expect(stats.new_crops.pluck(:name)).to eq ['maize']
    end
  end

  describe '#fastest_harvest' do
    before do
      slow = plant(tomato, Date.new(2025, 1, 1))
      harvest(slow, Date.new(2025, 4, 1))
      quick = plant(maize, Date.new(2025, 2, 1))
      harvest(quick, Date.new(2025, 3, 3))
      harvest(quick, Date.new(2025, 3, 10))
    end

    it 'is the planting first harvested soonest after planting' do
      expect(stats.fastest_harvest.slice(:name, :days)).to eq(name: 'maize', days: 30)
    end

    it 'leaves out plantings first harvested before the period' do
      old = plant(tomato, Date.new(2024, 10, 1))
      harvest(old, Date.new(2024, 10, 2))
      harvest(old, Date.new(2025, 1, 1))
      expect(stats.fastest_harvest[:name]).to eq 'maize'
    end
  end

  describe '#months' do
    before do
      tomatoes = plant(tomato, Date.new(2025, 3, 1))
      harvest(tomatoes, Date.new(2025, 7, 4))
      harvest(tomatoes, Date.new(2025, 7, 5))
    end

    it 'has every month of the period' do
      expect(stats.months.pluck(:month)).to eq((1..12).map { |month| format('2025-%02d', month) })
    end

    it 'counts the plantings and harvests of each month' do
      expect(stats.months.values_at(2, 6)).to eq [{ month: '2025-03', plantings: 1, harvests: 0, jobs_done: 0, observations: 0 },
                                                  { month: '2025-07', plantings: 0, harvests: 2, jobs_done: 0, observations: 0 }]
    end

    it 'picks the month with the most harvests as the busiest' do
      expect(stats.busiest_month).to eq(month: '2025-07', harvests: 2)
    end

    context 'with a July to June period' do
      let(:period) { YearSummary.period_for('matariki-2026') }

      it 'starts in July' do
        expect(stats.months.first[:month]).to eq '2025-07'
      end
    end
  end

  describe '#photos' do
    let(:tomatoes) { plant(tomato, Date.new(2025, 3, 1)) }
    let!(:march) { create(:photo, owner: member, created_at: Time.zone.local(2025, 3, 5)) }
    let!(:tomato_photo) { create(:photo, owner: member, created_at: Time.zone.local(2025, 4, 5)) }
    let!(:later_april) { create(:photo, owner: member, created_at: Time.zone.local(2025, 4, 20)) }

    before do
      tomatoes.photos << tomato_photo
      create(:photo, owner: member, created_at: Time.zone.local(2024, 4, 5))
    end

    it 'counts the photos added in the period' do
      expect(stats.photos[:count]).to eq 3
    end

    it 'leaves out photos of seed packets' do
      seed = create(:seed, owner: member, crop: tomato)
      packet = create(:photo, owner: member, created_at: Time.zone.local(2025, 5, 1))
      PhotoAssociation.create!(photo: packet, photographable: seed, crop: tomato, label: 'front')
      expect(stats.photos[:count]).to eq 3
    end

    it 'picks the newest photo of the top crop' do
      expect(stats.photos[:top_crop_photo_id]).to eq tomato_photo.id
    end

    it 'picks the newest photo of each month' do
      expect(stats.photos[:monthly_photo_ids]).to eq [march.id, later_april.id]
    end

    it 'names the most photographed crop' do
      expect(stats.photos[:most_photographed]).to include(name: 'tomato', photos: 1)
    end
  end

  describe '#posts' do
    let(:friend) { create(:member) }
    let!(:quiet) { create(:post, author: member, subject: 'Quiet', body: 'four five', published_at: in_period + 1.day) }
    let!(:chatty) { create(:post, author: member, subject: 'Chatty', body: 'one two three', published_at: in_period) }

    before do
      create(:post, author: member, subject: 'Old', published_at: Time.zone.local(2024, 6, 1))
      create_list(:comment, 2, commentable: chatty, author: friend)
      create(:comment, commentable: chatty, author: member)
    end

    it 'counts the posts' do
      expect(stats.posts[:count]).to eq 2
    end

    it 'counts the words' do
      expect(stats.posts[:words]).to eq 5
    end

    it 'picks the post with the most comments from others' do
      expect(stats.posts[:most_commented]).to include(post_id: chatty.id, comments: 2, commenters: 1)
    end

    it 'lists the others' do
      expect(stats.posts[:others].pluck(:post_id)).to eq [quiet.id]
    end

    it 'names the crop mentioned in the most posts' do
      chatty.update!(body: "I love [#{maize.name}](crop)")
      expect(stats.posts[:top_crop]).to include(name: 'maize', posts: 1)
    end

    context 'without posts in the period' do
      let(:period) { Date.new(2023, 1, 1)..Date.new(2023, 12, 31) }

      it { expect(stats.posts).to eq(count: 0) }
    end
  end

  describe '#conversations' do
    let(:sam) { create(:member) }
    let(:kate) { create(:member) }

    before do
      create_list(:comment, 2, author: member, commentable: create(:post, author: sam), created_at: in_period)
      create(:comment, author: member, commentable: create(:post, author: kate), created_at: in_period)
      create(:comment, author: sam, commentable: plant(tomato, Date.new(2025, 3, 1)), created_at: in_period)
      create(:comment, author: member, commentable: create(:post, author: member), created_at: in_period)
      create(:comment, author: kate, commentable: create(:post, author: member), created_at: Time.zone.local(2024, 1, 1))
    end

    it 'counts the comments given on other people’s things' do
      expect(stats.conversations[:given]).to eq 3
    end

    it 'counts the comments received from others' do
      expect(stats.conversations[:received]).to eq 1
    end

    it 'lists the people they exchanged most comments with' do
      expect(stats.conversations[:top_people].map { |person| person.slice(:member_id, :given, :received) })
        .to eq [{ member_id: sam.id, given: 2, received: 1 }, { member_id: kate.id, given: 1, received: 0 }]
    end

    it 'counts the gardeners whose posts they commented on' do
      expect(stats.conversations[:gardeners_commented_on]).to eq 2
    end
  end

  describe '#still_growing' do
    before do
      plant(tomato, Date.new(2025, 3, 1))
      plant(tomato, Date.new(2025, 3, 1), finished: true, finished_at: Date.new(2025, 11, 1))
      plant(tomato, Date.new(2025, 3, 1), finished: true, finished_at: Date.new(2026, 2, 1))
      plant(tomato, Date.new(2026, 3, 1))
    end

    it 'counts the plantings in the ground at the end of the period' do
      expect(stats.still_growing).to eq 2
    end

    it 'leaves out one with a finish date in the period, though not ticked as finished' do
      member.plantings.first.update_columns(finished: false, finished_at: Date.new(2025, 11, 1)) # rubocop:disable Rails/SkipsModelValidations
      expect(stats.still_growing).to eq 1
    end
  end

  describe '#succession_run' do
    it 'is the longest run of one crop sown 14 to 42 days apart' do
      [1, 20, 30, 70, 200].each { |day| plant(tomato, Date.new(2025, 1, 1) + day) }
      expect(stats.succession_run).to eq 3
    end
  end

  describe '#busiest_sprint' do
    it 'is the most plantings within 90 days' do
      [1, 50, 90, 91, 200].each { |day| plant(tomato, Date.new(2025, 1, 1) + day) }
      expect(stats.busiest_sprint).to eq 3
    end
  end

  describe '#type_metrics' do
    subject(:metrics) { stats.type_metrics }

    context 'when the member joined in the period' do
      let(:member) { create(:member, created_at: in_period) }

      it { expect(metrics[:joined_in_period]).to be true }
    end

    it 'says whether they planted before the period' do
      plant(tomato, Date.new(2024, 1, 1))
      expect(metrics[:planted_before]).to be true
    end

    it 'counts perennial plantings' do
      plant(create(:perennial_crop), Date.new(2025, 2, 1))
      plant(tomato, Date.new(2025, 2, 1))
      expect(metrics[:perennial_plantings]).to eq 1
    end

    it 'counts seeds saved from their own plantings' do
      parent = plant(tomato, Date.new(2024, 1, 1))
      create(:seed, owner: member, crop: tomato, parent_planting: parent, saved_at: Date.new(2025, 3, 1))
      create(:seed, owner: member, crop: tomato, source: 'my own seed saving', saved_at: Date.new(2025, 3, 1))
      create(:seed, owner: member, crop: tomato, source: 'seed catalogue', created_at: in_period)
      expect(metrics[:seeds_saved]).to eq 2
    end

    it 'counts packets friends claimed from their stall' do
      stall = create(:stall, :open, member:, claim_area: 'anywhere')
      create(:claim, stall_seed: create(:stall_seed, stall:), created_at: in_period)
      expect(metrics[:seeds_passed_on]).to eq 1
    end

    it 'adds comments, swaps, follows and posts for neighbourliness' do
      create(:comment, author: member, commentable: create(:post), created_at: in_period)
      create(:follow, follower: member, created_at: in_period)
      create(:post, author: member, published_at: in_period)
      expect(metrics[:neighbourly]).to eq 3
    end

    it 'counts the months with a planting or harvest' do
      tomatoes = plant(tomato, Date.new(2025, 2, 1))
      harvest(tomatoes, Date.new(2025, 5, 1))
      expect(metrics[:active_months]).to eq 2
    end

    it 'counts harvests weighed or counted' do
      tomatoes = plant(tomato, Date.new(2025, 2, 1))
      harvest(tomatoes, Date.new(2025, 5, 1))
      harvest(tomatoes, Date.new(2025, 5, 2), quantity: nil, weight_quantity: nil)
      expect(metrics[:harvests_measured]).to eq 1
    end

    it 'counts plantings with a photo' do
      plant(tomato, Date.new(2025, 2, 1)).photos << create(:photo, owner: member)
      plant(tomato, Date.new(2025, 2, 1))
      expect(metrics[:plantings_photographed]).to eq 1
    end
  end
end

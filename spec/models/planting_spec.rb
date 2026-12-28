# frozen_string_literal: true

require 'rails_helper'

describe Planting do
  let(:crop)         { create(:tomato)                                                            }
  let(:garden_owner) { create(:member, login_name: 'hatupatu')                                    }
  let(:garden)       { create(:garden, owner: garden_owner, name: 'Springfield Community Garden') }
  let(:planting)     { create(:planting, crop:, garden:, owner: garden.owner) }

  describe 'short code assignment' do
    it 'assigns a code when creating a planting' do
      expect(planting.reload.short_code).to match(/\A[2-9A-HJ-NP-Z]{4}\z/)
    end

    context 'with a missing short code' do
      before do
        planting.update_column(:short_code, nil) # rubocop:disable Rails/SkipsModelValidations
        allow(described_class).to receive(:generate_short_code).with(planting.owner).and_return('AB23')
      end

      it 'assigns a code when saving an existing planting' do
        planting.save!

        expect(planting.reload.short_code).to eq('AB23')
      end

      it 'assigns a code when saving without validation' do
        planting.save!(validate: false)

        expect(planting.reload.short_code).to eq('AB23')
      end
    end

    context 'with an existing short code' do
      it 'preserves the code when saving' do
        original_code = planting.short_code
        planting.save!

        expect(planting.reload.short_code).to eq(original_code)
      end
    end
  end

  describe 'planting lifespan predictions' do
    context 'no predications data yet' do
      describe 'planting planted, not finished' do
        let(:planting) { create(:planting, planted_at: 30.days.ago, finished_at: nil, finished: false) }

        it { expect(planting.crop.median_lifespan).to be_nil }
        it { expect(planting.expected_lifespan).to be_nil }
        it { expect(planting.age_in_days).to eq(30) }
        it { expect(planting.percentage_grown).to be_nil }
      end

      describe 'planting not planted yet' do
        let(:planting) { create(:planting, planted_at: nil, finished_at: nil, finished: false) }

        it { expect(planting.crop.median_lifespan).to be_nil }
        it { expect(planting.expected_lifespan).to be_nil }
        it { expect(planting.age_in_days).to be_nil }
        it { expect(planting.percentage_grown).to eq(0) }
      end

      describe 'planting finished, no planted_at' do
        let(:planting) { create(:planting, planted_at: nil, finished_at: 1.day.ago, finished: true) }

        it { expect(planting.crop.median_lifespan).to be_nil }
        it { expect(planting.expected_lifespan).to be_nil }
        it { expect(planting.age_in_days).to be_nil }
        it { expect(planting.percentage_grown).to eq(100) }
      end

      describe 'planting all finished' do
        let(:planting) { create(:planting, planted_at: 30.days.ago, finished_at: 10.days.ago, finished: true) }

        it { expect(planting.crop.median_lifespan).to be_nil }
        it { expect(planting.expected_lifespan).to eq(20) }
        it { expect(planting.age_in_days).to eq(20) }
        it { expect(planting.percentage_grown).to eq(100) }
      end

      describe 'planting finishing in the future' do
        let(:planting) { create(:planting, planted_at: 30.days.ago, finished_at: 10.days.from_now, finished: false) }

        it { expect(planting.expected_lifespan).to eq(40) }
        it { expect(planting.age_in_days).to eq(30) }
        it { expect(planting.percentage_grown).to eq(75) }
      end
    end

    context 'lots of data' do
      before do
        create(:planting, crop: planting.crop, planted_at: 10.days.ago)
        create(:planting, crop: planting.crop, planted_at: 100.days.ago, finished_at: 50.days.ago)
        create(:planting, crop: planting.crop, planted_at: 100.days.ago, finished_at: 51.days.ago)
        create(:planting, crop: planting.crop, planted_at: 2.years.ago, finished_at: 50.days.ago)
        create(:planting, crop: planting.crop, planted_at: 150.days.ago, finished_at: 100.days.ago)
        planting.crop.update_lifespan_medians
      end

      it { expect(planting.crop.median_lifespan).to eq 50 }

      describe 'planting 30 days ago, not finished' do
        let(:planting) { create(:planting, planted_at: 30.days.ago) }

        before { PlantingPredictions.refresh(planting) }

        # 30 / 50 = 60%
        it { expect(planting.percentage_grown).to eq 60.0 }
        # planted 30 days ago
        it { expect(planting.age_in_days).to eq 30 }
        # means 20 days to go
        it { expect(planting.tap { PlantingPredictions.refresh(_1) }.finish_predicted_at).to eq Time.zone.today + 20.days }
      end

      describe 'child crop uses parent data' do
        let(:child_crop)     { create(:crop, parent: crop, name: 'child')                   }
        let(:child_planting) { create(:planting, crop: child_crop, planted_at: 30.days.ago) }

        before { PlantingPredictions.refresh(child_planting) }

        # not data for this crop
        it { expect(child_crop.median_lifespan).to be_nil }
        # 30 / 50 = 60%
        it { expect(child_planting.percentage_grown).to eq 60.0 }
        # planted 30 days ago
        it { expect(child_planting.age_in_days).to eq 30 }
        # means 20 days to go
        it { expect(child_planting.tap { PlantingPredictions.refresh(_1) }.finish_predicted_at).to eq Time.zone.today + 20.days }
      end

      describe 'planting not planted yet' do
        let(:planting) { create(:planting, planted_at: nil, finished_at: nil) }

        it { expect(planting.percentage_grown).to eq 0 }
      end

      describe 'planting finished 10 days, but was never planted' do
        let(:planting) { create(:planting, planted_at: nil, finished_at: 10.days.ago) }

        it { expect(planting.percentage_grown).to eq 100 }
      end

      describe 'planted 30 days ago, finished 10 days ago' do
        let(:planting) { create(:planting, planted_at: 30.days.ago, finished_at: 10.days.ago) }

        it { expect(planting.age_in_days).to eq 20 }
        it { expect(planting.percentage_grown).to eq 100 }
      end
    end
  end

  describe '#progress_state' do
    let(:planting) { described_class.new }

    def states(finished: false, super_late: false, late: false, harvest_time: false)
      allow(planting).to receive_messages(finished?: finished, super_late?: super_late, late?: late,
                                          harvest_time?: harvest_time)
      planting.progress_state
    end

    it { expect(states).to eq :growing }
    it { expect(states(harvest_time: true)).to eq :harvesting }
    it { expect(states(late: true, harvest_time: true)).to eq :late }
    it { expect(states(late: true, super_late: true)).to eq :super_late }
    it { expect(states(finished: true, late: true)).to eq :finished }
  end

  describe 'planting first harvest preductions' do
    context 'no data' do
      let(:planting) { create(:planting) }

      it { expect(planting.crop.median_days_to_first_harvest).to be_nil }
      it { expect(planting.crop.median_days_to_last_harvest).to be_nil }
      it { expect(planting.days_to_first_harvest).to be_nil }
      it { expect(planting.days_to_last_harvest).to be_nil }
      it { expect(planting.expected_lifespan).to be_nil }
    end

    context 'lots of data' do
      let(:crop) { create(:crop) }
      # this is a method so it creates a new one each time

      def one_hundred_day_old_planting
        create(:planting, crop:, planted_at: 100.days.ago)
      end
      before do
        # 50 days to harvest
        create(:harvest, harvested_at: 50.days.ago, crop: planting.crop,
                                    planting: one_hundred_day_old_planting)
        # 20 days to harvest
        create(:harvest, harvested_at: 80.days.ago, crop: planting.crop,
                                    planting: one_hundred_day_old_planting)
        # 10 days to harvest
        create(:harvest, harvested_at: 90.days.ago, crop: planting.crop,
                                    planting: one_hundred_day_old_planting)

        planting.crop.plantings.each(&:update_harvest_days!)
        planting.crop.update_lifespan_medians
        planting.crop.update_harvest_medians
      end

      it { expect(crop.median_days_to_first_harvest).to eq(20) }

      describe 'sets median time to harvest' do
        let(:planting) { create(:planting, crop:, planted_at: Time.zone.today) }

        it { expect(planting.tap { PlantingPredictions.refresh(_1) }.first_harvest_predicted_at).to eq(Time.zone.today + 20.days) }
      end

      describe 'harvest still growing' do
        let(:planting) { create(:planting, crop:, planted_at: Time.zone.today) }

        before { PlantingPredictions.refresh(planting) }

        it { expect(planting.before_harvest_time?).to be true }
        it { expect(planting.harvest_time?).to be false }
      end

      describe 'harvesting ready now' do
        let(:planting) { create(:planting, crop:, planted_at: 21.days.ago) }

        before { PlantingPredictions.refresh(planting) }

        it { expect(planting.tap { PlantingPredictions.refresh(_1) }.first_harvest_predicted_at).to eq(1.day.ago.to_date) }
        it { expect(planting.before_harvest_time?).to be false }
        it { expect(planting.harvest_time?).to be true }
      end
    end

    describe 'planting has no harvests' do
      let(:planting) { create(:planting) }

      before do
        planting.update_harvest_days!
        planting.crop.update_harvest_medians
      end

      it { expect(planting.days_to_first_harvest).to be_nil }
      it { expect(planting.days_to_last_harvest).to be_nil }
    end

    describe 'planting has first harvest' do
      let(:planting) { create(:planting, planted_at: 100.days.ago) }

      before do
        create(:harvest,
               planting:,
               crop:         planting.crop,
               harvested_at: 10.days.ago)
        planting.update_harvest_days!
        planting.crop.update_harvest_medians
      end

      it { expect(planting.days_to_first_harvest).to eq(90) }
      it { expect(planting.days_to_last_harvest).to be_nil }
      it { expect(planting.crop.median_days_to_first_harvest).to eq(90) }
      it { expect(planting.crop.median_days_to_last_harvest).to be_nil }
    end

    describe 'planting has last harvest' do
      let(:planting) { create(:planting, planted_at: 100.days.ago, finished_at: 1.day.ago, finished: true) }

      before do
        create(:harvest, planting:, crop: planting.crop, harvested_at: 90.days.ago)
        create(:harvest, planting:, crop: planting.crop, harvested_at: 10.days.ago)
        planting.update_harvest_days!
        planting.crop.update_harvest_medians
      end

      it { expect(planting.days_to_first_harvest).to eq(10) }
      it { expect(planting.days_to_last_harvest).to eq(90) }
      it { expect(planting.crop.median_days_to_first_harvest).to eq(10) }
      it { expect(planting.crop.median_days_to_last_harvest).to eq(90) }
    end
  end

  describe 'planting perennial' do
    let(:crop) { create(:crop, name: 'feijoa', perennial: true) }

    it { expect(planting.perennial?).to be true }

    describe 'no harvest to predict from' do
      it { expect(planting.harvest_months).to eq({}) }
    end

    describe 'harvests used to predict' do
      before do
        create(:harvest, planting:, crop:, harvested_at: '1 May 2019')
        create(:harvest, planting:, crop:, harvested_at: '18 June 2019')
        create_list(:harvest, 4, planting:, crop:, harvested_at: '18 August 2019')
      end

      it { expect(planting.harvest_months).to eq(5 => 1, 6 => 1, 8 => 4) }
    end

    describe 'nearby plantings used to predict' do
      # Note the locations used need to be stubbed in geocoder
      let(:garden) { create(:garden, location: 'Edinburgh', owner: garden_owner) }

      before do
        # Near by planting with harvests
        nearby_garden = create(:garden, location: 'Greenwich, UK')
        nearby_planting = create(:planting,
                                 crop:,
                                 garden:     nearby_garden,
                                 owner:      nearby_garden.owner,
                                 planted_at: '1 January 2000')
        create(:harvest, planting: nearby_planting, crop:,
                                    harvested_at: '1 May 2019')
        create(:harvest, planting: nearby_planting, crop:,
                                    harvested_at: '18 June 2019')
        create_list(:harvest, 4, planting: nearby_planting, crop:,
                                            harvested_at: '18 August 2008')

        # far away planting harvests
        faraway_garden = create(:garden, location: 'Amundsen-Scott Base, Antarctica')
        faraway_planting = create(:planting, garden: faraway_garden, crop:,
                                                        owner: faraway_garden.owner, planted_at: '16 May 2001')

        create_list(:harvest, 4, planting: faraway_planting, crop:,
                                            harvested_at: '18 December 2006')
      end

      it { expect(planting.harvest_months).to eq(5 => 1, 6 => 1, 8 => 4) }
    end
  end

  it 'has an owner' do
    planting.owner.should be_an_instance_of Member
  end

  it "generates a location" do
    planting.location.should eq garden.location
  end

  it "has a slug" do
    planting.slug.should match(/^hatupatu-springfield-community-garden-tomato$/)
  end

  it 'sorts in reverse creation order' do
    @planting2 = create(:planting)
    described_class.first.should eq @planting2
  end

  describe '#planted?' do
    it "is false for future plantings" do
      planting = create(:planting, planted_at: Time.zone.today + 1)
      expect(planting.planted?).to be(false)
    end

    it "is false for never planted" do
      planting = create(:planting, planted_at: nil)
      expect(planting.planted?).to be(false)
    end

    it "is true for past plantings" do
      planting = create(:planting, planted_at: Time.zone.today - 1)
      expect(planting.planted?).to be(true)
    end
  end

  context 'delegation' do
    it 'system name' do
      planting.crop_name.should eq planting.crop.name
    end

    it 'wikipedia url' do
      planting.crop_en_wikipedia_url.should eq planting.crop.en_wikipedia_url
    end

    it 'default scientific name' do
      planting.crop_default_scientific_name.should eq planting.crop.default_scientific_name
    end

    it 'plantings count' do
      planting.crop_plantings_count.should eq planting.crop.plantings_count
    end
  end

  context 'alternate name' do
    let(:alternate) { FactoryBot.create(:alternate_eggplant) }
    let(:planting) { FactoryBot.build(:planting, crop: alternate.crop) }

    it 'displays the crop name by default' do
      expect(planting.display_name).to eq 'eggplant'
    end

    it 'displays the chosen alternate name' do
      planting.alternate_name = alternate
      expect(planting.display_name).to eq 'aubergine'
      expect(planting.to_s).to include 'aubergine'
    end

    it 'rejects an alternate name from a different crop' do
      planting.alternate_name = FactoryBot.create(:alternate_name)
      expect(planting).not_to be_valid
    end
  end

  context 'quantity' do
    it 'allows integer quantities' do
      @planting = build(:planting, quantity: 99)
      @planting.should be_valid
    end

    it "doesn't allow decimal quantities" do
      @planting = build(:planting, quantity: 99.9)
      @planting.should_not be_valid
    end

    it "doesn't allow non-numeric quantities" do
      @planting = build(:planting, quantity: 'foo')
      @planting.should_not be_valid
    end

    it "allows blank quantities" do
      @planting = build(:planting, quantity: nil)
      @planting.should be_valid
      @planting = build(:planting, quantity: '')
      @planting.should be_valid
    end
  end

  context 'sunniness' do
    let(:planting) { create(:sunny_planting) }

    it 'has a sunniness value' do
      planting.sunniness.should eq 'sun'
    end

    it 'all three valid sunniness values should work' do
      ['sun', 'shade', 'semi-shade', nil, ''].each do |s|
        @planting = build(:planting, sunniness: s)
        @planting.should be_valid
      end
    end

    it 'refuses invalid sunniness values' do
      @planting = build(:planting, sunniness: 'not valid')
      @planting.should_not be_valid
      @planting.errors[:sunniness].should include("not valid is not a valid sunniness value")
    end
  end

  context 'planted from' do
    it 'has a planted_from value' do
      @planting = create(:seed_planting)
      @planting.planted_from.should eq 'seed'
    end

    it 'all valid planted_from values should work' do
      [
        'seed', 'seedling', 'cutting', 'root division',
        'runner', 'bare root plant', 'advanced plant',
        'graft', 'layering', 'bulb', 'root/tuber', nil, ''
      ].each do |p|
        @planting = build(:planting, planted_from: p)
        @planting.should be_valid
      end
    end

    it 'accepts volunteer as a planted_from value' do
      expect(build(:planting, planted_from: 'volunteer')).to be_valid
    end

    it 'refuses invalid planted_from values' do
      @planting = build(:planting, planted_from: 'not valid')
      @planting.should_not be_valid
      @planting.errors[:planted_from].should include("not valid is not a valid planting method")
    end
  end

  # we decided that all the tests for the planting/photo association would
  # be done on this side, not on the photos side
  context 'photos' do
    let(:planting) { create(:planting) }
    let(:photo) { create(:photo, owner_id: planting.owner_id) }

    before { planting.photos << photo }

    it 'has a photo' do
      expect(planting.photos.first).to eq photo
    end

    it 'is found in has_photos scope' do
      expect(described_class.has_photos).to include(planting)
    end

    it 'deletes association with photos when photo is deleted' do
      photo.destroy
      planting.reload
      expect(planting.photos).to be_empty
    end

    it 'has a default photo' do
      expect(planting.default_photo).to eq photo
    end

    it 'chooses the most recent photo' do
      @photo2 = create(:photo, owner: planting.owner)
      planting.photos << @photo2
      expect(planting.default_photo).to eq @photo2
    end

    context 'with the photos preloaded' do
      subject(:loaded) { described_class.includes(:photos).find(planting.id) }

      let!(:liked) { create(:photo, owner: planting.owner, likes_count: 3).tap { |photo| planting.photos << photo } }

      before { create(:photo, owner: planting.owner).tap { |photo| planting.photos << photo } }

      it 'has loaded them' do
        expect(loaded.photos).to be_loaded
      end

      it 'chooses the most liked photo' do
        expect(loaded.default_photo).to eq liked
      end

      it 'chooses the same photo the database would' do
        expect(loaded.default_photo).to eq planting.default_photo
      end
    end

    describe '#thumbnail_url' do
      let(:crop_photo) { create(:photo) }

      it 'returns its own default photo if present' do
        expect(planting.thumbnail_url).to eq photo.fullsize_url
      end

      it 'falls back to crop default photo if no planting photo is present' do
        planting_without_photo = create(:planting, crop:)
        PhotoAssociation.create!(photo: crop_photo, photographable: crop)
        expect(planting_without_photo.thumbnail_url).to eq crop_photo.fullsize_url
      end

      it 'returns nil if neither planting nor crop has a photo' do
        planting_without_photo = create(:planting, crop:)
        expect(planting_without_photo.thumbnail_url).to be_nil
      end
    end
  end

  context "finished" do
    it 'has finished fields' do
      @planting = create(:finished_planting)
      @planting.finished.should be true
      @planting.finished_at.should be_an_instance_of Date
    end

    it 'has finished scope' do
      @p = create(:planting)
      @f = create(:finished_planting)
      described_class.finished.should include @f
      described_class.finished.should_not include @p
    end

    it 'has current scope' do
      @p = create(:planting)
      @f = create(:finished_planting)
      described_class.current.should include @p
      described_class.current.should_not include @f
    end

    context "finished date validation" do
      it 'requires finished date after planting date' do
        @f = build(:finished_planting, planted_at: '2014-01-01', finished_at: '2013-01-01')
        @f.should_not be_valid
      end

      it 'allows just the planted date' do
        @f = build(:planting, planted_at: '2013-01-01', finished_at: nil)
        @f.should be_valid
      end

      it 'allows just the finished date' do
        @f = build(:planting, finished_at: '2013-01-01', planted_at: nil)
        @f.should be_valid
      end
    end
  end

  context "failed" do
    let(:failed_planting) { create(:planting, failed: true) }

    it 'has a failed field' do
      expect(failed_planting.failed).to be true
    end

    it 'has a failed scope' do
      @p = create(:planting)
      @f = create(:planting, failed: true)
      described_class.failed.should include @f
      described_class.failed.should_not include @p
    end

    it 'is not included in the active scope' do
      @p = create(:planting)
      @f = create(:planting, failed: true)
      described_class.active.should include @p
      described_class.active.should_not include @f
    end

    it 'cannot be finished and failed' do
      @f = build(:planting, finished: true, failed: true)
      @f.should_not be_valid
    end

    it 'is not finished' do
      @f = build(:planting, finished: true, failed: true)
      expect(@f.finished?).to be false
    end
  end

  it 'excludes deleted members' do
    expect(described_class.joins(:owner).all).to include(planting)
    planting.owner.destroy
    expect(described_class.joins(:owner).all).not_to include(planting)
  end

  context 'ancestry' do
    let(:parent_seed) { create(:seed) }
    let(:planting) { create(:planting, parent_seed:) }

    it "planting has a parent seed" do
      expect(planting.parent_seed).to eq(parent_seed)
    end

    it "seed has a child planting" do
      expect(parent_seed.child_plantings).to eq [planting]
    end

    describe 'grandchildren' do
      let(:grandchild_seed) { create(:seed, parent_planting: planting) }

      it { expect(grandchild_seed.parent_planting).to eq planting }
      it { expect(grandchild_seed.parent_planting.parent_seed).to eq parent_seed }
    end
  end

  describe 'active scope' do
    let(:member) { create(:member) }
    let!(:planting) do
      create(:planting, owner: member, garden: member.gardens.first)
    end
    let!(:finished_planting) do
      create(:finished_planting, owner: member, garden: member.gardens.first)
    end
    let!(:failed_planting) do
      create(:planting, failed: true, owner: member, garden: member.gardens.first)
    end

    it { expect(member.plantings.active).to include(planting) }
    it { expect(member.plantings.active).not_to include(finished_planting) }
    it { expect(member.plantings.active).not_to include(failed_planting) }
  end

  describe 'homepage' do
    subject { described_class.homepage_records(100) }

    let!(:interesting_planting) { create(:planting, :with_photo) }
    let!(:finished_interesting_planting) { create(:finished_planting, :with_photo) }
    let!(:planting) { create(:planting) }

    it { expect(subject.count).to eq 3 }
    it { expect(subject.map(&:id)).to include(interesting_planting.id, finished_interesting_planting.id, planting.id) }
  end

  it 'is invalid, rather than raising, when it has no garden' do
    planting = build(:planting, garden: nil)

    expect(planting).not_to be_valid
    expect(planting.errors[:garden]).to be_present
  end

  describe 'its plants' do
    let(:bed) { create(:garden, owner: garden_owner, name: 'Sunny bed', grid_columns: 4, grid_rows: 3) }

    def planting_of(quantity)
      create(:planting, crop:, garden: bed, owner: garden_owner, quantity:)
    end

    # Most plantings never go on a layout, so they get plants only once theirs is used.
    it "has none until its garden's layout is used, then one per plant" do
      planting = planting_of(5)
      expect(planting.plants).to be_empty

      bed.prepare_layout
      expect(planting.plants.count).to eq 5
      expect(planting.plants).to all(satisfy { |plant| !plant.placed? })
    end

    it 'treats a blank quantity as a single plant, so there is something to place' do
      planting = planting_of(nil)
      bed.prepare_layout

      expect(planting.plant_count).to eq 1
      expect(planting.plants.count).to eq 1
    end

    it 'has none for a quantity of zero, as when every plant has gone to the compost' do
      planting = planting_of(0)
      bed.prepare_layout

      expect(planting.plant_count).to eq 0
      expect(planting.plants).to be_empty
    end

    it "doesn't make plants when the quantity changes, until it is on a layout" do
      planting = planting_of(2)
      planting.update!(quantity: 5)

      expect(planting.plants).to be_empty
    end

    it 'adds plants when the quantity grows, once it is on a layout' do
      planting = planting_of(2)
      bed.prepare_layout
      planting.update!(quantity: 5)

      expect(planting.plants.count).to eq 5
    end

    it 'takes the unplaced plants away first when the quantity shrinks' do
      planting = planting_of(4)
      bed.prepare_layout
      placed = planting.plants.first
      placed.update!(bed_x: 1, bed_y: 1)

      planting.update!(quantity: 2)

      expect(planting.plants.count).to eq 2
      expect(planting.plants).to include(placed)
    end

    it 'lifts placed plants only when it has to' do
      planting = planting_of(3)
      bed.prepare_layout
      planting.plants.each_with_index { |plant, i| plant.update!(bed_x: i, bed_y: 0) }

      planting.update!(quantity: 1)

      expect(planting.plants.count).to eq 1
    end

    it 'stops at the cap, however many the quantity says' do
      planting = planting_of(Planting::MAX_PLANTS + 50)
      bed.prepare_layout

      expect(planting.plants.count).to eq Planting::MAX_PLANTS
      expect(planting).to be_plants_capped
    end

    it 'destroys its plants with it' do
      planting = planting_of(3)
      bed.prepare_layout

      expect { planting.destroy }.to change(Plant, :count).by(-3)
    end
  end

  describe 'sowing from expired seeds' do
    let(:seed) { create(:seed, plant_before_year: 2025) }
    let(:planting) { create(:planting, parent_seed: seed, planted_at:) }

    context 'when sown after the packet year' do
      let(:planted_at) { Date.new(2026, 3, 1) }

      it { expect(planting).to be_sown_from_expired_seeds }
    end

    context 'when sown in the packet year' do
      let(:planted_at) { Date.new(2025, 6, 1) }

      it { expect(planting).not_to be_sown_from_expired_seeds }
    end

    context 'without a parent seed' do
      subject(:planting) { create(:planting, planted_at: Date.new(2026, 3, 1)) }

      it { is_expected.not_to be_sown_from_expired_seeds }
    end

    context 'when the packet date changes later' do
      let(:planted_at) { Date.new(2026, 3, 1) }

      before do
        planting
        seed.update!(plant_before_year: 2030)
      end

      it 'remembers the date at the time' do
        expect(planting.reload).to be_sown_from_expired_seeds
      end
    end
  end

  describe '#transplant_to' do
    subject(:moved) { planting.transplant_to(garden, on: Time.zone.today) }

    let(:owner) { create(:member) }
    let(:garden) { create(:garden, owner:) }
    let(:nursery) { owner.nursery! }
    let(:planting) { create(:planting, owner:, garden: nursery, quantity: 6, planted_at: 5.days.ago.to_date) }

    it 'is the same planting, now in the garden' do
      expect(moved).to eq(planting).and have_attributes(garden:)
    end

    it 'keeps its sow date and is not finished' do
      expect(moved).to have_attributes(planted_at: 5.days.ago.to_date, finished: false)
    end

    it 'does not make another planting' do
      planting
      expect { moved }.not_to change(described_class, :count)
    end

    it 'records the garden it was in, and for which days' do
      moved
      expect(planting.histories).to contain_exactly(
        have_attributes(garden: nursery, started_on: 5.days.ago.to_date, ended_on: Time.zone.today)
      )
    end

    context 'when transplanting part of a batch' do
      subject(:moved) { planting.transplant_to(garden, quantity: '4') }

      it 'moves the requested quantity into the destination' do
        expect(moved).to have_attributes(quantity: 4, garden:, source_planting: planting)
      end

      it 'saves the transplanted planting' do
        expect(moved).to be_persisted
      end

      it 'assigns a new short code' do
        expect(moved.short_code).not_to eq planting.short_code
      end

      it 'leaves the remainder in the nursery' do
        moved
        expect(planting.reload).to have_attributes(quantity: 2, garden: nursery)
      end

      it 'preserves the sowing date' do
        expect(moved.planted_at).to eq planting.planted_at
      end

      it 'records the nursery history' do
        expect(moved.histories.first).to have_attributes(garden: nursery, started_on: planting.planted_at)
      end

      it 'links the original to the transplanted planting' do
        moved
        expect(planting.reload.transplanted_plantings).to include moved
      end

      it 'does not duplicate harvest counts' do
        expect(moved.harvests_count).to eq 0
      end

      context 'with an unauthorized garden owner' do
        let(:garden) { create(:garden) }

        it 'does not subtract from the source' do
          moved
          expect(planting.reload.quantity).to eq 6
        end

        it 'does not save a new planting' do
          planting
          expect { moved }.not_to change(described_class, :count)
        end
      end
    end

    context 'when transplanting the whole batch explicitly' do
      it 'keeps the same planting' do
        expect(planting.transplant_to(garden, quantity: '6')).to eq planting
      end
    end

    context 'with an invalid transplant quantity' do
      [0, -1, 7, '1.5', 'abc', ''].each do |amount|
        it "rejects #{amount.inspect}" do
          expect(planting.transplant_to(garden, quantity: amount).errors[:quantity]).not_to be_empty
        end
      end
    end

    context 'when moved again' do
      let(:third) { create(:garden, owner:) }

      before do
        planting.transplant_to(garden, on: 2.days.ago.to_date)
        planting.transplant_to(third, on: Time.zone.today)
      end

      it 'has a record for each garden it left, oldest first' do
        expect(planting.histories.map(&:garden)).to eq [nursery, garden]
      end

      it 'says the second garden started when the first was left' do
        expect(planting.histories.last.started_on).to eq 2.days.ago.to_date
      end
    end

    context 'when it cannot be moved' do
      subject(:moved) { planting.transplant_to(create(:garden)) }

      it { expect(moved.errors).not_to be_empty }
      it('records nothing') { expect { moved }.not_to change(PlantingHistory, :count) }
    end
  end

  describe '#variety' do
    subject(:planting) { create(:planting, parent_seed: seed) }

    let(:seed) { create(:seed, variety: 'Brandywine') }

    it 'copies the variety of its parent seed' do
      expect(planting.reload.variety).to eq 'Brandywine'
    end

    it 'keeps the variety when the seed is edited' do
      planting
      seed.update!(variety: 'Roma')
      expect(planting.reload.variety).to eq 'Brandywine'
    end

    it 'keeps the variety when the seed is removed' do
      planting
      seed.destroy!
      expect(planting.reload.variety).to eq 'Brandywine'
    end

    it 'allows the variety to be changed' do
      planting.update!(variety: 'Roma')
      expect(planting.reload.variety).to eq 'Roma'
    end

    it 'allows the variety to be cleared' do
      planting.update!(variety: '')
      expect(planting.reload.variety).to be_nil
    end

    it 'preserves an explicitly supplied variety' do
      planting = create(:planting, parent_seed: seed, variety: 'Roma')
      expect(planting.reload.variety).to eq 'Roma'
    end

    it 'saves a variety without a parent seed' do
      planting = create(:planting, parent_seed: nil, variety: 'Roma')
      expect(planting.reload.variety).to eq 'Roma'
    end

    it 'rejects varieties longer than a seed variety' do
      planting = build(:planting, variety: 'a' * 101)
      planting.validate
      expect(planting.errors).to be_of_kind(:variety, :too_long)
    end

    context 'when the parent seed names no variety' do
      let(:seed) { create(:seed, variety: '') }

      it { expect(planting.reload.variety).to be_nil }
    end

    it 'is nil without a parent seed' do
      expect(build(:planting, parent_seed: nil).variety).to be_nil
    end
  end

  describe '#with_variety' do
    it 'puts the variety in brackets after the name' do
      planting = build(:planting, variety: 'Brandywine')
      expect(planting.with_variety('tomato')).to eq 'tomato (Brandywine)'
    end

    it 'is just the name without a variety' do
      expect(build(:planting, parent_seed: nil).with_variety('tomato')).to eq 'tomato'
    end
  end

  describe '#heat_so_far and #heat_needed' do
    let(:garden) { create(:garden).tap { |g| g.update_columns(latitude: -41.29, longitude: 174.78) } } # rubocop:disable Rails/SkipsModelValidations
    let(:crop) { create(:crop, growing_degree_days: 600) }
    let(:planting) do
      create(:planting, crop:, garden:, owner: garden.owner, planted_at: Date.new(2026, 10, 1),
                        finished: true, finished_at: Date.new(2026, 10, 3))
    end

    before do
      (Date.new(2026, 9, 30)..Date.new(2026, 10, 5)).each { |date| create(:weather_reading, date:, temp_max_c: 20.0, temp_min_c: 10.0) }
    end

    it 'adds up the heat above the default base from planting to its last day' do
      expect(planting.heat_so_far).to eq 15
    end

    it 'needs the heat the crop is set to' do
      expect(planting.heat_needed).to eq 600
    end

    context 'when the crop has no figure' do
      let(:crop) { create(:crop, growing_degree_days: nil) }

      it 'does not know the heat needed' do
        expect(planting.heat_needed).to be_nil
      end
    end

    context 'when no weather was collected for its days' do
      before { WeatherReading.delete_all }

      it 'has no heat so far, rather than none' do
        expect(planting.heat_so_far).to be_nil
      end
    end

    context 'when the crop is a perennial' do
      let(:crop) { create(:crop, growing_degree_days: 600, perennial: true) }

      it 'has no heat so far' do
        expect(planting.heat_so_far).to be_nil
      end
    end

    context 'when the garden has no location' do
      before { garden.update_columns(latitude: nil, longitude: nil) } # rubocop:disable Rails/SkipsModelValidations

      it 'does not know the heat so far' do
        expect(planting.heat_so_far).to be_nil
      end
    end
  end

  describe '#weather_readings' do
    subject(:readings) { planting.weather_readings }

    let(:garden) { create(:garden).tap { |g| g.update_columns(latitude: -41.29, longitude: 174.78) } } # rubocop:disable Rails/SkipsModelValidations
    let(:planting) do
      create(:planting, garden:, owner: garden.owner, planted_at: Date.new(2026, 10, 1), finished: true, finished_at: Date.new(2026, 10, 3))
    end

    before do
      (Date.new(2026, 9, 30)..Date.new(2026, 10, 5)).each { |date| create(:weather_reading, date:) }
      create(:weather_reading, date: Date.new(2026, 10, 2), latitude: 51.5, longitude: 0.0)
    end

    it 'covers planting to finishing' do
      expect(readings.map(&:date)).to eq((Date.new(2026, 10, 1)..Date.new(2026, 10, 3)).to_a)
    end

    context 'when the garden has no location' do
      before { garden.update_columns(latitude: nil, longitude: nil) } # rubocop:disable Rails/SkipsModelValidations

      it { is_expected.to be_empty }
    end

    context 'when the planting is running late' do
      let(:today) { Time.zone.today }
      let(:planting) { create(:planting, crop: create(:crop, median_lifespan: 3), garden:, owner: garden.owner, planted_at: today - 10) }

      before { ((today - 10)..today).each { |date| create(:weather_reading, date:) } }

      it 'carries on to today' do
        expect(readings.maximum(:date)).to eq today
      end
    end

    context 'when the planting is over a year old' do
      let(:today) { Time.zone.today }
      let(:planting) { create(:planting, garden:, owner: garden.owner, planted_at: today - 800) }

      before do
        WeatherReading.delete_all
        ((today - 400)..today).each { |date| create(:weather_reading, date:) }
      end

      it 'starts a year before today' do
        expect(readings.minimum(:date)).to eq today - 365
      end
    end
  end

  describe '#weather_last_day' do
    let(:today) { Date.new(2026, 10, 31) }

    it 'is today for a planting still growing' do
      expect(build(:planting, planted_at: today - 20).weather_last_day(today)).to eq today
    end

    it 'is the finishing day for a finished planting' do
      expect(build(:planting, planted_at: today - 20, finished: true, finished_at: today - 5).weather_last_day(today)).to eq today - 5
    end

    it 'is the due day for a failed planting that is past it' do
      planting = build(:planting, crop: create(:crop, median_lifespan: 10), planted_at: today - 20, failed: true)
      expect(planting.weather_last_day(today)).to eq today - 10
    end
  end

  describe '#weather_due_on' do
    subject(:due) { build(:planting, crop:, planted_at: Date.new(2026, 11, 22)).weather_due_on }

    context 'with a crop lifespan' do
      let(:crop) { create(:crop, median_lifespan: 100, median_days_to_last_harvest: 50) }

      it('uses it') { expect(due).to eq Date.new(2026, 11, 22) + 100 }
    end

    context 'without a lifespan, for an annual with a median to its last harvest' do
      let(:crop) { create(:crop, perennial: false, median_days_to_last_harvest: 123) }

      it('uses the last harvest') { expect(due).to eq Date.new(2026, 11, 22) + 123 }
    end

    context 'without either, with EcoCrop data' do
      let(:crop) { create(:crop, ecocrop_record: create(:ecocrop_data, gmin: 160, gmax: 240)) }

      it('uses the middle of its crop cycle') { expect(due).to eq Date.new(2026, 11, 22) + 200 }
    end

    context 'with an EcoCrop cycle of 0 days' do
      let(:crop) { create(:crop, ecocrop_record: create(:ecocrop_data, gmin: 0, gmax: 0)) }

      it('is nil') { expect(due).to be_nil }
    end

    context 'without anything to go on' do
      let(:crop) { create(:crop) }

      it('is nil') { expect(due).to be_nil }
    end
  end

  describe '#abandoned?' do
    let(:today) { Date.new(2026, 11, 11) }
    let(:crop) { create(:crop, median_lifespan: 100) }

    def abandoned(planted_at:, **attributes)
      build(:planting, crop:, planted_at:, **attributes).abandoned?(today)
    end

    it 'is true a year and a day past when it was due' do
      expect(abandoned(planted_at: today - 100 - 366)).to be true
    end

    it 'is false exactly a year past when it was due' do
      expect(abandoned(planted_at: today - 100 - 365)).to be false
    end

    it 'is false while it is still within its time' do
      expect(abandoned(planted_at: today - 50)).to be false
    end

    it 'is false once it is marked finished' do
      expect(abandoned(planted_at: today - 1000, finished: true, finished_at: today - 800)).to be false
    end

    it 'is false for a failed planting' do
      expect(abandoned(planted_at: today - 1000, failed: true)).to be false
    end

    context 'when we cannot say when it was due' do
      let(:crop) { create(:crop) }

      it('is false') { expect(abandoned(planted_at: today - 3000)).to be false }
    end

    describe 'what it means for the weather' do
      let(:planting) { build(:planting, crop:, planted_at: today - 1000) }

      it 'ends the weather on the day it was due' do
        expect(planting.weather_last_day(today)).to eq planted_at_plus_lifespan(planting)
      end

      it 'shows its own life, not the last year to date' do
        expect(planting.weather_first_day(today)).to eq planting.planted_at
      end

      it 'expects no more weather' do
        planting.garden.update_columns(latitude: -41.29, longitude: 174.78) # rubocop:disable Rails/SkipsModelValidations
        expect(planting.expected_weather_readings(after: nil)).to be_empty
      end

      def planted_at_plus_lifespan(planting)
        planting.planted_at + 100
      end
    end
  end

  describe '#expected_weather_readings' do
    subject(:expected) { planting.expected_weather_readings }

    let(:today) { Time.zone.today }
    let(:garden) { create(:garden).tap { |g| g.update_columns(latitude: -41.29, longitude: 174.78) } } # rubocop:disable Rails/SkipsModelValidations
    let(:crop) { create(:crop, median_lifespan: 10) }
    let(:planting) { create(:planting, crop:, garden:, owner: garden.owner, planted_at: today - 4) }

    before do
      create(:weather_reading, date: today - 3)
      create(:weather_reading, date: (today + 2).prev_year, rainfall_mm: 7.0)
    end

    it 'moves last year\'s readings forward a year' do
      expect(expected.map(&:date)).to eq [today + 2]
    end

    it 'carries last year\'s values' do
      expect(expected.first.rainfall_mm).to eq 7.0
    end

    context 'when the planting is finished' do
      let(:planting) do
        create(:planting, crop:, garden:, owner: garden.owner, planted_at: today - 4, finished: true, finished_at: today - 1)
      end

      it { is_expected.to be_empty }
    end
  end

  describe '.growing_counts_by_garden' do
    let(:garden) { create(:garden) }
    let(:other) { create(:garden) }

    before do
      create_list(:planting, 2, garden:, owner: garden.owner)
      create(:planting, garden:, owner: garden.owner, finished: true)
      create(:planting, garden: other, owner: other.owner)
    end

    it 'counts the plantings still growing in each garden' do
      expect(described_class.growing_counts_by_garden([garden.id, other.id])).to eq(garden.id => 2, other.id => 1)
    end

    it 'leaves out gardens it was not asked about' do
      expect(described_class.growing_counts_by_garden([garden.id])).not_to have_key(other.id)
    end
  end

  describe '#weather_pending?' do
    subject(:pending) { planting.weather_pending? }

    let(:today) { Time.zone.today }
    let(:garden) { create(:garden).tap { |g| g.update_columns(latitude: -41.29, longitude: 174.78) } } # rubocop:disable Rails/SkipsModelValidations
    let(:planting) { create(:planting, garden:, owner: garden.owner, planted_at: today - 3) }

    it { is_expected.to be true }

    context 'when the garden has no location' do
      before { garden.update_columns(latitude: nil, longitude: nil) } # rubocop:disable Rails/SkipsModelValidations

      it { is_expected.to be false }
    end

    context 'when the garden is a nursery' do
      before { garden.update_columns(nursery: true) } # rubocop:disable Rails/SkipsModelValidations

      it { is_expected.to be false }
    end

    context 'when the planting is not planted yet' do
      let(:planting) { create(:planting, garden:, owner: garden.owner, planted_at: today + 5) }

      it { is_expected.to be false }
    end

    context 'when the planting finished a few days ago' do
      let(:planting) { create(:planting, garden:, owner: garden.owner, planted_at: today - 20, finished: true, finished_at: today - 3) }

      it { is_expected.to be true }
    end

    context 'when the planting finished long ago' do
      let(:planting) { create(:planting, garden:, owner: garden.owner, planted_at: today - 200, finished: true, finished_at: today - 100) }

      it { is_expected.to be false }
    end
  end
end

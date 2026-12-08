# frozen_string_literal: true

require 'rails_helper'

describe NeighboursHelper do
  def item_for(record, type)
    Neighbours::Item.new(type:, record:, at: nil, subject: nil)
  end

  describe '#subject_path' do
    it 'is the owner\'s list of jobs, for a job' do
      job = create(:job)
      expect(helper.subject_path(job)).to eq member_jobs_path(job.owner)
    end

    it 'is its own page, for anything else' do
      planting = create(:planting)
      expect(helper.subject_path(planting)).to eq planting_path(planting)
    end
  end

  describe '#polaroid_caption' do
    let(:crop) { build(:crop, name: 'carrot') }

    it 'names a harvest' do
      expect(helper.polaroid_caption(build(:harvest, crop:))).to eq I18n.t('neighbours.caption.harvest', crop: 'carrot')
    end

    it 'names a seed packet' do
      expect(helper.polaroid_caption(build(:seed, crop:))).to eq I18n.t('neighbours.caption.seed', crop: 'carrot')
    end

    it 'names a planting' do
      expect(helper.polaroid_caption(build(:planting, crop:))).to eq I18n.t('neighbours.caption.planting', crop: 'carrot')
    end

    it 'is the garden\'s name for a garden' do
      expect(helper.polaroid_caption(build(:garden, name: 'The Deck'))).to eq 'The Deck'
    end

    it 'is empty for a photo that is not of anything' do
      expect(helper.polaroid_caption(build(:photo))).to be_nil
    end
  end

  describe 'pictures in an entry' do
    let(:crop) { create(:crop) }
    let(:planting) { create(:planting, crop:) }
    let(:entry) { Neighbours::Entry.new(owner: planting.owner, day: Time.zone.today, items: [item_for(planting, 'planting')]) }

    before { Rails.cache.clear }

    # A crop's photos are photos of its plantings, here another gardener's.
    def add_crop_photo
      other = create(:planting, crop:)
      other.photos << create(:photo, owner: other.owner)
    end

    context 'with a planting that has no photo of its own, and a crop that has one' do
      before { add_crop_photo }

      it 'has no gardener photo' do
        expect(helper.entry_images(entry)).to be_empty
      end

      it 'has the crop and its photo as a card' do
        expect(helper.entry_crop_cards(entry)).to eq [{ crop:, url: crop.thumbnail_url }]
      end
    end

    context 'with a planting that has a photo of its own' do
      let(:photo) { create(:photo, owner: planting.owner) }

      before do
        add_crop_photo
        planting.photos << photo
      end

      it 'has the planting photo as a gardener photo' do
        expect(helper.entry_images(entry).pluck(:link)).to eq [planting]
      end

      it 'captions the photo with what it is of' do
        expect(helper.entry_images(entry).pluck(:caption)).to eq ["#{crop.name} planting"]
      end

      it 'has no crop card' do
        expect(helper.entry_crop_cards(entry)).to be_empty
      end
    end

    context 'with a crop that has no photo' do
      it 'has no crop card' do
        expect(helper.entry_crop_cards(entry)).to be_empty
      end
    end

    context 'with two plantings of the same crop' do
      let(:other) { create(:planting, crop:) }
      let(:entry) do
        Neighbours::Entry.new(owner: planting.owner, day: Time.zone.today,
                              items: [item_for(planting, 'planting'), item_for(other, 'planting')])
      end

      before { add_crop_photo }

      it 'has one card for the crop' do
        expect(helper.entry_crop_cards(entry).size).to eq 1
      end
    end
  end

  describe 'pictures of an animal in an entry' do
    let(:animal) { create(:domesticated_animal, category: 'goat') }
    let(:items) { [item_for(animal, 'animal_added')] }
    let(:entry) { Neighbours::Entry.new(owner: animal.owner, day: Time.zone.today, items:) }

    before { Rails.cache.clear }

    context 'without a photo' do
      it 'has the drawing of its kind' do
        expect(helper.entry_images(entry).pluck(:url)).to match [%r{/assets/animals/goat.*\.svg}]
      end

      it 'links to the animal' do
        expect(helper.entry_images(entry).pluck(:link)).to eq [animal]
      end

      it 'captions the drawing with its name' do
        expect(helper.entry_images(entry).pluck(:caption)).to eq [animal.name]
      end
    end

    context 'when it has been finished without a photo' do
      let(:items) { [item_for(animal, 'animal_finished')] }

      it 'has no drawing' do
        expect(helper.entry_images(entry)).to be_empty
      end
    end

    context 'with a photo that is also in the entry' do
      let(:photo) { create(:photo, owner: animal.owner) }
      let(:items) { [item_for(animal, 'animal_added'), Neighbours::Item.new(type: 'photo', record: photo, at: nil, subject: animal)] }

      before { animal.photos << photo }

      it 'shows the photo once' do
        expect(helper.entry_images(entry).size).to eq 1
      end

      it 'shows the photo, not the drawing' do
        expect(helper.entry_images(entry).pluck(:url)).to eq [photo.thumbnail_url]
      end

      it 'captions it with the animal\'s name' do
        expect(helper.entry_images(entry).pluck(:caption)).to eq [animal.name]
      end
    end
  end

  describe '#entry_likeable' do
    let(:planting) { create(:planting) }
    let(:photo) { create(:photo, owner: planting.owner) }

    def entry_of(*items)
      Neighbours::Entry.new(owner: planting.owner, day: Time.zone.today, items:)
    end

    it 'is the one thing they did' do
      expect(helper.entry_likeable(entry_of(item_for(planting, 'planting')))).to eq planting
    end

    it 'is the photo, when that is all there is of one thing' do
      item = Neighbours::Item.new(type: 'photo', record: photo, at: nil, subject: planting)
      expect(helper.entry_likeable(entry_of(item))).to eq photo
    end

    it 'is nothing when a photo is of another thing' do
      item = Neighbours::Item.new(type: 'photo', record: photo, at: nil, subject: create(:harvest, owner: planting.owner))
      expect(helper.entry_likeable(entry_of(item_for(planting, 'planting'), item))).to be_nil
    end

    it 'is nothing when there is a seed packet photo too' do
      packet = Neighbours::Item.new(type: 'photo', record: photo, at: nil, subject: create(:seed), side: 'front')
      expect(helper.entry_likeable(entry_of(item_for(planting, 'planting'), packet))).to be_nil
    end

    it 'is nothing when they did several things' do
      expect(helper.entry_likeable(entry_of(item_for(planting, 'planting'), item_for(create(:planting), 'planting')))).to be_nil
    end
  end

  describe '#entry_thread' do
    subject(:thread) { helper.entry_thread(entry) }

    let(:member) { create(:member) }
    let(:planting) { create(:planting) }
    let(:day) { Date.new(2026, 10, 12) }
    let(:comment) { create(:comment, commentable: DayUpdate.from_key(DayUpdate.key(planting.owner.id, day))) }
    let(:entry) do
      Neighbours::Entry.new(owner: planting.owner, day:, items: [item_for(planting, 'planting')], comments: [comment])
    end

    before do
      allow(helper).to receive_messages(current_member: member, member_signed_in?: true)
    end

    it 'is on the day, asked for by its key' do
      expect(thread).to include(commentableType: 'DayUpdate', commentableId: "#{planting.owner.id}:2026-10-12")
    end

    it 'has the comments as the feed draws them' do
      expect(thread[:comments].pluck(:author)).to eq [comment.author.login_name]
    end

    it 'says who is writing' do
      expect(thread[:member][:name]).to eq member.login_name
    end

    context 'when nobody is signed in' do
      before { allow(helper).to receive_messages(current_member: nil, member_signed_in?: false) }

      it 'has nobody writing' do
        expect(thread[:member]).to be_nil
      end
    end

    context 'when the day has not been commented on' do
      let(:entry) { Neighbours::Entry.new(owner: planting.owner, day:, items: [item_for(planting, 'planting')]) }

      it 'has no comments' do
        expect(thread).to include(comments: [])
      end
    end
  end

  describe 'the comments someone made' do
    subject(:sentence) { helper.entry_lines(entry).first.last }

    let(:planting) { create(:planting) }
    let(:comment) { create(:comment, commentable: planting, body: 'Lovely *and* sweet') }
    let(:entry) { Neighbours::Entry.new(owner: comment.author, day: Time.zone.today, items: [item_for(comment, 'comment')]) }

    it 'says whose thing it was on' do
      expect(sentence).to include(CGI.escapeHTML("#{planting.owner.login_name}'s #{planting.crop.name} planting"))
    end

    it 'says what they said, without the formatting' do
      expect(sentence).to include('“Lovely and sweet”')
    end

    it 'links to the comments on the thing' do
      expect(sentence).to include("href=\"#{planting_path(planting)}#comments\"")
    end
  end

  describe '#entry_lines' do
    subject(:sentence) { helper.entry_lines(entry).first.last }

    let(:planting) { create(:planting) }
    let(:entry) do
      Neighbours::Entry.new(owner: planting.owner, day: Time.zone.today, items: [item_for(observation, 'observation')])
    end
    let(:observation) { create(:observation, planting:, kind: 'flowering') }

    it 'links to the planting observed' do
      expect(Capybara.string(sentence)).to have_link(planting.crop.name, href: planting_path(planting))
    end

    it 'says the kind of observation' do
      expect(sentence).to include(helper.observation_kind_label('flowering').downcase)
    end

    context 'with a photo as well' do
      let(:photo_item) { Neighbours::Item.new(type: 'photo', record: create(:photo, owner: planting.owner), at: nil, subject: planting) }
      let(:entry) do
        Neighbours::Entry.new(owner: planting.owner, day: Time.zone.today, items: [item_for(observation, 'observation'), photo_item])
      end

      it 'has no line for the photo' do
        expect(helper.entry_lines(entry).size).to eq 1
      end
    end

    context 'with photos of both sides of a seed packet' do
      let(:seed) { create(:seed, owner: planting.owner) }
      let(:entry) do
        items = %w(back front).map do |side|
          Neighbours::Item.new(type: 'photo', record: create(:photo, owner: seed.owner), at: nil, subject: seed, side:)
        end
        Neighbours::Entry.new(owner: seed.owner, day: Time.zone.today, items:)
      end

      it 'says the front and back of the packet were added, once' do
        link = "<a href=\"#{seed_path(seed)}\">#{seed.crop.name}</a>"
        expected = I18n.t('neighbours.group.seed_packet_html', crop: link, sides: I18n.t('neighbours.packet_sides.front_back'))
        expect(helper.entry_lines(entry).pluck(1)).to eq [expected]
      end
    end

    context 'without a kind' do
      let(:observation) { create(:observation, planting:, kind: nil) }

      it 'leaves the kind out' do
        expect(sentence).not_to include('(')
      end
    end
  end

  describe '#entry_lines for a comment' do
    let(:owner) { create(:member) }
    let(:day) { Date.new(2026, 10, 12) }
    let(:comment) { create(:comment, commentable: DayUpdate.from_key(DayUpdate.key(owner.id, day))) }
    let(:entry) { Neighbours::Entry.new(owner: comment.author, day: Time.zone.today, items: [item_for(comment, 'comment')]) }
    let(:sentence) { helper.entry_lines(entry).first.last }

    context 'when it is on someone\'s day' do
      it 'says whose day, and which' do
        said = I18n.t('neighbours.comment_on.day_update', owner: owner.login_name, date: l(day, format: '%-d %b'))
        expect(sentence).to include(ERB::Util.html_escape(said))
      end
    end
  end

  describe '#season_start' do
    it 'is the first of the month a season begins in' do
      expect(helper.season_start(Date.new(2026, 10, 20))).to eq Date.new(2026, 9, 1)
    end

    it 'belongs to the year before in January' do
      expect(helper.season_start(Date.new(2027, 1, 15))).to eq Date.new(2026, 12, 1)
    end
  end

  describe '#season_heading' do
    let(:start) { Date.new(2026, 12, 1) }
    let(:member) { build(:member, latitude: -41.29) }

    it 'names the season in the southern hemisphere' do
      neighbours = instance_double(Neighbours, member:, hemispheres: [:southern])
      expect(strip_tags(helper.season_heading(start, neighbours)).squish).to eq 'Summer 2026'
    end

    it 'names both when the feed spans the world' do
      neighbours = instance_double(Neighbours, member:, hemispheres: %i(southern northern))
      expect(strip_tags(helper.season_heading(start, neighbours)).squish).to eq 'Summer 2026 · Winter in the northern hemisphere'
    end

    it 'gives each season its icon' do
      neighbours = instance_double(Neighbours, member:, hemispheres: %i(southern northern))
      expect(helper.season_heading(start, neighbours)).to include('fa-sun').and include('fa-snowflake')
    end

    it 'is nothing when nobody has said where they live' do
      neighbours = instance_double(Neighbours, member:, hemispheres: [])
      expect(helper.season_heading(start, neighbours)).to be_nil
    end
  end

  describe '#layout_plants' do
    subject(:plants) { helper.layout_plants(garden) }

    let(:garden) { create(:garden, grid_columns: 20, grid_rows: 10) }
    let(:crop) { create(:crop, default_diameter: 4) }
    let(:planting) { create(:planting, garden:, owner: garden.owner, crop:, quantity: 1) }

    before { planting.plants.first_or_create!.update!(bed_x: 5, bed_y: 5) }

    it 'sizes a plant by its crop when it has not been resized' do
      expect(plants.map(&:diameter)).to eq [4]
    end

    it 'gives a large plant an icon' do
      expect(plants.map(&:icon)).to eq [true]
    end

    context 'with a plant too small to see an icon' do
      let(:crop) { create(:crop, default_diameter: 1) }

      it 'draws it as a dot' do
        expect(plants.map(&:icon)).to eq [false]
      end
    end
  end
end

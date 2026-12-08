# frozen_string_literal: true

require 'rails_helper'

describe Neighbours do
  subject(:neighbours) { described_class.new(member, scope:) }

  let(:scope) { nil }
  let(:member) { create_located_member('Wellington, NZ', -41.29, 174.78) }

  before { Rails.cache.clear }

  def gardener(latitude:, longitude:)
    create_located_member("Somewhere #{SecureRandom.hex(4)}", latitude, longitude)
  end

  describe '#scope' do
    it 'is auto unless asked for one we have' do
      expect([described_class.new(member, scope: 'bogus').scope, described_class.new(member, scope: 'nearby').scope]).to eq %w(auto nearby)
    end
  end

  describe '#place' do
    it 'is the first part of where they live' do
      expect(neighbours.place).to eq 'Wellington'
    end
  end

  describe '#rings' do
    it 'stops at the first ring when it holds enough people' do
      3.times { gardener(latitude: -41.3, longitude: 174.8) }
      far = gardener(latitude: -36.85, longitude: 174.76) # Auckland

      expect(neighbours.rings.map(&:searched)).to eq [true, false, false]
      expect(neighbours.nearby_members).not_to include(far)
    end

    it 'widens, without repeating anyone, when few are close' do
      close = gardener(latitude: -41.3, longitude: 174.8)
      region = gardener(latitude: -40.9, longitude: 175.0) # Upper Hutt, about 40 km
      far = gardener(latitude: -36.85, longitude: 174.76)

      expect(neighbours.rings.map(&:people)).to eq [[close], [region], [far]]
      expect(neighbours).to be_widened
    end

    it 'leaves out people they follow, themselves and people they block' do
      followed = gardener(latitude: -41.3, longitude: 174.8)
      blocked = gardener(latitude: -41.3, longitude: 174.8)
      member.follows.create!(followed:)
      member.blocks.create!(blocked:)

      expect(neighbours.nearby_members).to be_empty
    end

    it 'is empty without a location' do
      member.update!(location: '', latitude: nil, longitude: nil)
      expect(neighbours.rings).to be_empty
    end

    context 'when looking anywhere' do
      let(:scope) { 'anywhere' }

      it 'has the one ring, nearest first' do
        far = gardener(latitude: -36.85, longitude: 174.76)
        close = gardener(latitude: -41.3, longitude: 174.8)

        expect(neighbours.rings.map(&:people)).to eq [[close, far]]
      end
    end
  end

  describe '#suggestions' do
    let(:garden) { member.gardens.first }
    let(:crop) { create(:crop, name: 'garlic') }
    let(:other) { create(:member) }

    before do
      create(:planting, owner: member, garden:, crop:)
      create(:planting, owner: other, garden: other.gardens.first, crop:)
    end

    it 'suggests people growing the same crops, and says which' do
      expect(neighbours.suggestions.map { |suggestion| [suggestion.member, suggestion.crops] }).to eq [[other, ['garlic']]]
    end

    it 'suggests people their friends follow, and says who' do
      friend = create(:member)
      popular = create(:member)
      member.follows.create!(followed: friend)
      friend.follows.create!(followed: popular)

      suggestion = neighbours.suggestions.find { |candidate| candidate.member == popular }
      expect(suggestion.followed_by).to eq [friend]
    end

    it 'leaves out people they follow or have dismissed' do
      member.member_dismissals.create!(dismissed: other)
      expect(neighbours.suggestions).to be_empty
    end

    it 'is only for the auto scope' do
      expect(described_class.new(member, scope: 'following').suggestions).to be_empty
    end
  end

  describe '#posts' do
    it 'has recent posts by people they follow and people nearby' do
      followed = create(:member)
      member.follows.create!(followed:)
      near = gardener(latitude: -41.3, longitude: 174.8)
      mine = create(:post, author: followed)
      theirs = create(:post, author: near)
      create(:post, author: create(:member))

      expect(neighbours.posts).to contain_exactly(mine, theirs)
    end

    it 'has their own posts' do
      own = create(:post, author: member)
      expect(neighbours.posts).to include(own)
    end
  end

  describe '#feed' do
    let(:friend) { create(:member) }

    before { member.follows.create!(followed: friend) }

    it 'groups what people did by day, newest first, tagging how they are connected' do
      near = gardener(latitude: -41.3, longitude: 174.8)
      create(:planting, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 12))
      create(:harvest, owner: near, harvested_at: Date.new(2026, 10, 13))

      days = neighbours.feed
      expect(days.map(&:day)).to eq [Date.new(2026, 10, 13), Date.new(2026, 10, 12)]
      expect(days.flat_map(&:updates).map { |entry| [entry.owner, entry.tag] }).to eq [[near, :near], [friend, :following]]
    end

    it 'puts what one person did in a day into one entry' do
      create(:planting, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 12))
      create(:planting, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 12))

      expect(neighbours.feed.flat_map(&:updates).map { |entry| entry.items.size }).to eq [2]
    end

    it 'leaves out strangers' do
      create(:planting, owner: create(:member), planted_at: Date.new(2026, 10, 12))
      expect(neighbours.feed).to be_empty
    end

    it 'says when there are more days to show' do
      create_list(:planting, Neighbours::FEED_EVENTS + 1, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 12))
      shown = neighbours.feed.flat_map(&:updates).sum { |entry| entry.items.size }
      expect([shown, neighbours.more_feed?]).to eq [Neighbours::FEED_EVENTS, true]
      expect(described_class.new(member, offset: Neighbours::FEED_EVENTS).feed.flat_map(&:updates).sum { |entry| entry.items.size }).to eq 1
    end

    context 'with a larger limit' do
      subject(:larger) { described_class.new(member, limit: Neighbours::FEED_EVENTS + 5) }

      before { create_list(:planting, Neighbours::FEED_EVENTS + 5, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 12)) }

      it 'shows that many events' do
        expect(larger.feed.flat_map(&:updates).sum { |entry| entry.items.size }).to eq Neighbours::FEED_EVENTS + 5
      end

      it 'carries on after them' do
        expect(larger.next_offset).to eq Neighbours::FEED_EVENTS + 5
      end
    end
  end

  describe '#lede' do
    it 'depends on how many people they follow, and whether nearby widened' do
      gardener(latitude: -41.3, longitude: 174.8)
      expect(neighbours.lede).to eq :none
      member.follows.create!(followed: create(:member))
      expect(described_class.new(member).lede).to eq :few
    end
  end

  describe 'with the me scope' do
    subject(:neighbours) { described_class.new(member, scope: 'me') }

    let(:friend) { create(:member) }

    before { member.follows.create!(followed: friend) }

    it 'has what the member did' do
      planting = create(:planting, owner: member, garden: member.gardens.first, planted_at: Date.new(2026, 10, 1))

      expect(neighbours.feed.flat_map(&:updates).flat_map(&:items).map(&:record)).to eq [planting]
    end

    it 'leaves out the people they follow' do
      create(:planting, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 1))

      expect(neighbours.feed).to be_empty
    end

    it 'does not look for people nearby' do
      expect(neighbours.shows_nearby?).to be false
    end
  end

  describe '#hemispheres' do
    it 'has their own first, then the other' do
      friend = create_located_member('Oslo', 59.9, 10.7)
      member.follows.create!(followed: friend)

      expect(described_class.new(member).hemispheres).to eq %i(southern northern)
    end

    it 'has one when everyone is in the same half' do
      friend = create_located_member('Auckland', -36.85, 174.76)
      member.follows.create!(followed: friend)

      expect(described_class.new(member).hemispheres).to eq [:southern]
    end
  end

  describe '#feed photos and layouts' do
    let(:friend) { create(:member) }
    let(:planting) { create(:planting, owner: friend, garden: friend.gardens.first, planted_at: Date.new(2026, 10, 1)) }

    before { member.follows.create!(followed: friend) }

    it 'says a photo is of the planting it is attached to, and groups photos of it' do
      2.times { planting.photos << create(:photo, owner: friend) }

      entry = neighbours.feed.flat_map(&:updates).find { |candidate| candidate.photos.any? }
      expect(entry.photo_subjects).to eq [planting]
    end

    it 'says a photo is of the job it is attached to' do
      job = create(:job, owner: friend)
      job.photos << create(:photo, owner: friend)

      entry = neighbours.feed.flat_map(&:updates).find { |candidate| candidate.photos.any? }
      expect(entry.photo_subjects).to eq [job]
    end

    it 'says a photo is of the animal it is attached to', flipper: :domesticated_animals do
      animal = create(:domesticated_animal, owner: friend)
      animal.photos << create(:photo, owner: friend)

      entry = neighbours.feed.flat_map(&:updates).find { |candidate| candidate.photos.any? }
      expect(entry.photo_subjects).to eq [animal]
    end

    context 'with a photo of a seed packet' do
      let(:seed) { create(:seed, owner: friend) }
      let(:entry) { neighbours.feed.flat_map(&:updates).find { |candidate| candidate.packets.any? } }

      before { seed.photo_associations.create!(photo: create(:photo, owner: friend), label: 'back') }

      it 'says which side it is of' do
        expect(entry.packets.map(&:side)).to eq ['back']
      end

      it 'is not among the other photos' do
        expect(entry.photos).to be_empty
      end
    end

    describe 'comments people made' do
      let(:thing) { create(:planting) }
      let(:types) { neighbours.feed.flat_map(&:updates).flat_map(&:items).map(&:type) }

      context 'when someone they follow commented on anyone\'s thing' do
        before { create(:comment, author: friend, commentable: thing) }

        it 'has the comment' do
          expect(types).to include('comment')
        end
      end

      context 'when what they commented on has gone' do
        before do
          create(:comment, author: friend, commentable: thing)
          Planting.where(id: thing.id).delete_all
        end

        it 'leaves the comment out' do
          expect(types).not_to include('comment')
        end
      end

      context 'when it was on an observation of a planting whose owner has gone' do
        let(:observation) { create(:observation) }

        before do
          create(:comment, author: friend, commentable: observation)
          observation.planting.owner.discard
        end

        it 'leaves the comment out' do
          expect(types).not_to include('comment')
        end
      end

      context 'when someone nearby, not followed, commented' do
        before { create(:comment, author: gardener(latitude: -41.3, longitude: 174.8), commentable: thing) }

        it 'leaves the comment out' do
          expect(types).not_to include('comment')
        end
      end

      context 'with only themselves' do
        subject(:neighbours) { described_class.new(member, scope: 'me') }

        before { create(:comment, author: member, commentable: thing) }

        it 'has their own comment' do
          expect(types).to include('comment')
        end
      end
    end

    describe 'a day that was commented on' do
      let(:day) { Date.new(2026, 10, 12) }
      let(:update) { DayUpdate.from_key(DayUpdate.key(friend.id, day)) }
      let(:entries) { neighbours.feed.flat_map(&:updates) }

      context 'with its things gone' do
        before { create(:comment, commentable: update) }

        it 'is still in the feed, with nothing in it' do
          expect(entries.map { |entry| [entry.owner, entry.day, entry.items] }).to eq [[friend, day, []]]
        end
      end

      context 'with its things still there' do
        before do
          create(:comment, commentable: update)
          create(:harvest, owner: friend, harvested_at: day)
        end

        it 'is one entry' do
          expect(entries.size).to eq 1
        end
      end

      context 'when its comments have gone' do
        before { create(:comment, commentable: update).destroy }

        it 'is not in the feed' do
          expect(entries).to be_empty
        end
      end
    end

    describe 'comments' do
      let(:day) { Date.new(2026, 10, 12) }
      let(:entry) { neighbours.feed.flat_map(&:updates).find { |candidate| candidate.owner == friend } }
      let(:update) { DayUpdate.from_key(DayUpdate.key(friend.id, day)) }

      before { create(:harvest, owner: friend, harvested_at: day) }

      context 'when the day was commented on' do
        let!(:comment) { create(:comment, commentable: update) }

        it 'has its comments' do
          expect(entry.comments).to eq [comment]
        end
      end

      context 'when a thing that day was commented on, and not the day' do
        before { create(:comment, commentable: create(:planting, owner: friend, planted_at: day)) }

        it 'has none' do
          expect(entry.comments).to be_empty
        end
      end

      context 'when another day was commented on' do
        before { create(:comment, commentable: DayUpdate.from_key(DayUpdate.key(friend.id, day - 1))) }

        it 'has none' do
          expect(entry.comments).to be_empty
        end
      end
    end

    it 'has gardens whose layout was saved' do
      garden = friend.gardens.first
      garden.update!(layout_saved_at: Time.zone.local(2026, 10, 12, 9, 30))

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map { |item| [item.type, item.record] }).to include(['garden_layout', garden])
    end

    it 'has jobs people planned' do
      job = create(:job, owner: friend)

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map { |item| [item.type, item.record] }).to include(['job', job])
    end

    it 'has jobs people finished' do
      job = create(:job, owner: friend, finished: true)

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map { |item| [item.type, item.record] }).to include(['job_finished', job])
    end

    it 'leaves out a job that is not finished as a finished job' do
      create(:job, owner: friend, finished: false)

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map(&:type)).not_to include('job_finished')
    end

    it 'dates a finished job by when it was crossed off, not when it was due' do
      job = create(:job, owner: friend, due_date: Time.zone.today - 1.month, finished: true)
      job.update_column(:finished_at, Time.zone.now) # rubocop:disable Rails/SkipsModelValidations

      days = neighbours.feed.select { |day| day.updates.flat_map(&:items).any? { |item| item.type == 'job_finished' } }
      expect(days.first.day).to eq Time.zone.today
    end

    it 'dates a job by when it was planned, not when it is due' do
      create(:job, owner: friend, due_date: Time.zone.today + 1.month)

      expect(neighbours.feed.first.day).to eq Time.zone.today
    end

    it 'gives dates no time of day, whatever zone the database reads in' do
      create(:harvest, owner: friend, harvested_at: Date.new(2026, 10, 5))

      Time.use_zone('Pacific/Auckland') do
        expect(neighbours.feed.flat_map(&:updates).flat_map(&:items).map(&:at)).to all(be_nil)
      end
    end

    it 'has plantings that were finished' do
      planting.update!(finished: true, finished_at: Date.new(2026, 10, 5))

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map { |item| [item.type, item.record] }).to include(['planting_finished', planting])
    end

    it 'has what people observed in their plantings' do
      observation = create(:observation, planting:, observed_at: Time.zone.local(2026, 10, 12, 9, 30))

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map { |item| [item.type, item.record] }).to include(['observation', observation])
    end

    it 'gives an observation to whoever wrote it down' do
      observation = create(:observation, planting:, author: friend)

      entry = neighbours.feed.flat_map(&:updates).find { |candidate| candidate.items.any? { |item| item.record == observation } }
      expect(entry.owner).to eq friend
    end

    it 'has seeds that were finished' do
      seed = create(:seed, owner: friend, finished: true, finished_at: Date.new(2026, 10, 5))

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.map { |item| [item.type, item.record] }).to include(['seed_finished', seed])
    end

    context 'with animals', flipper: :domesticated_animals do
      let(:items) { neighbours.feed.flat_map(&:updates).flat_map(&:items) }

      it 'has animals that were added' do
        animal = create(:domesticated_animal, owner: friend)

        expect(items.map { |item| [item.type, item.record] }).to include(['animal_added', animal])
      end

      it 'has animals that died' do
        animal = create(:domesticated_animal, owner: friend, date_of_death: Date.new(2026, 10, 5))

        expect(items.map { |item| [item.type, item.record] }).to include(['animal_finished', animal])
      end

      it 'leaves out a death that has not happened yet' do
        create(:domesticated_animal, owner: friend, date_of_death: 1.week.from_now.to_date)

        expect(items.map(&:type)).not_to include('animal_finished')
      end

      it 'leaves out the animals of someone who is not followed or near' do
        create(:domesticated_animal, owner: create(:member))

        expect(items).to be_empty
      end
    end

    context 'without the animals feature' do
      it 'has no animals' do
        create(:domesticated_animal, owner: friend, date_of_death: Date.new(2026, 10, 5))

        expect(neighbours.feed.flat_map(&:updates).flat_map(&:items)).to be_empty
      end
    end

    it 'has plantings that were transplanted into another garden' do
      big_garden = create(:garden, owner: friend)
      planting.transplant_to(big_garden, on: Date.new(2026, 10, 12))

      items = neighbours.feed.flat_map(&:updates).flat_map(&:items)
      expect(items.select { |item| item.type == 'transplant' }.map { |item| item.record.moved_to }).to eq [big_garden]
    end
  end
end

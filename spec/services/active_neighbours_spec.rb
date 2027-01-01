# frozen_string_literal: true

require 'rails_helper'

describe ActiveNeighbours do
  subject(:people) { described_class.new(member).people }

  let(:member) { create_located_member('Wellington, NZ', -41.29, 174.78) }
  let(:friend) { create_located_member('Auckland', -36.85, 174.76) }
  let(:near) { create_located_member('Lower Hutt, NZ', -41.3, 174.8) }
  let(:yesterday) { Time.zone.yesterday }

  before { Rails.cache.clear }

  def plant(owner, planted_at)
    create(:planting, owner:, garden: owner.gardens.first, planted_at:)
  end

  it 'has the people they follow before those nearby' do
    member.follows.create!(followed: friend)
    plant(near, yesterday)
    plant(friend, yesterday - 5)
    expect(people.map { |person| [person.member, person.tag] }).to eq [[friend, :following], [near, :near]]
  end

  it 'counts each kind of thing, and the rest as updates' do
    2.times { plant(near, yesterday) }
    create(:job, owner: near)
    expect(people.first.counts).to eq('planting' => 2, 'update' => 1)
  end

  it 'gives the last day they did something' do
    [yesterday - 3, yesterday].each { |day| plant(near, day) }
    expect(people.first.last_day).to eq yesterday
  end

  it 'leaves out what is over a month old' do
    plant(near, yesterday - described_class::DAYS)
    expect(people).to be_empty
  end

  it 'leaves out people far away that they do not follow' do
    plant(friend, yesterday)
    expect(people).to be_empty
  end

  it 'leaves out the member themselves' do
    plant(member, yesterday)
    expect(people).to be_empty
  end

  it 'finds someone further out when those close by have done nothing' do
    Neighbours::MIN_NEARBY.times { create_located_member('Lower Hutt, NZ', -41.3, 174.8) }
    further_out = create_located_member('Kapiti, NZ', -40.93, 175.0)
    plant(further_out, yesterday)
    expect(people.map(&:member)).to eq [further_out]
  end

  it 'leaves out someone banned, whose comments are still there' do
    member.follows.create!(followed: friend)
    create(:comment, author: friend, commentable: create(:post))
    friend.discard
    expect(people).to be_empty
  end

  it 'leaves out someone banned since it was last worked out' do
    plant(near, yesterday)
    described_class.new(member).people
    near.discard
    expect(people).to be_empty
  end

  it 'has no more than a few' do
    (described_class::SHOWN + 1).times { plant(create_located_member('Lower Hutt, NZ', -41.3, 174.8), yesterday) }
    expect(people.size).to eq described_class::SHOWN
  end
end

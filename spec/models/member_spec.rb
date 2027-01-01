# frozen_string_literal: true

require 'rails_helper'

describe Member do
  describe '#usable_password?' do
    subject(:usable_password) { member.usable_password? }

    let(:member) { build(:member) }

    it 'recognizes a password signup' do
      expect(usable_password).to be true
    end

    context 'with an OAuth-generated password' do
      let(:member) { create(:member, settings: { 'password_set' => false }) }

      it 'does not offer the unknown password' do
        expect(usable_password).to be false
      end

      it 'recognizes a subsequently chosen password' do
        member.update!(password: 'a-new-password', password_confirmation: 'a-new-password')
        expect(member.reload).to be_usable_password
      end
    end

    context 'with a legacy email-less OAuth signup' do
      let(:member) { build(:member, email: nil, settings: { 'username' => 'confirmed' }) }

      it 'does not offer the unknown password' do
        expect(usable_password).to be false
      end
    end
  end

  context 'valid member' do
    let!(:member) { create(:member, login_name: 'hinemoa') }

    describe 'should be fetchable from the database' do
      subject { Member.find(member.id) }

      it { is_expected.to be_an_instance_of Member }
      it { expect(subject.encrypted_password).not_to be_nil }
    end

    describe 'should have a friendly slug' do
      it { expect(member.slug).to eq('hinemoa') }
    end

    it 'has a bio' do
      member.bio = 'I love seeds'
      expect(member.bio).to eq 'I love seeds'
    end

    it 'has a default garden' do
      expect(member.gardens.count).to eq 1
    end

    it "doesn't show email by default" do
      expect(member.show_email).to be false
    end

    it 'stringifies as the login_name' do
      expect(member.to_s).to eq 'hinemoa'
    end

    it 'is able to fetch posts' do
      post = create(:post, author: member)
      expect(member.posts).to eq [post]
    end

    it 'is able to fetch gardens' do
      expect(member.gardens.first.name).to eq "Garden"
    end

    it 'has many plantings' do
      create(:planting, owner: member)
      member.plantings.size.should eq 1
    end

    it "has many comments" do
      create(:comment, author: member)
      create(:comment, author: member)
      member.comments.size.should == 2
    end

    it "has many forums" do
      create(:forum, owner: member)
      create(:forum, owner: member)
      member.forums.size.should == 2
    end

    it "has many likes" do
      @post1 = create(:post, author: member)
      @post2 = create(:post, author: member)
      @like1 = create(:like, member:, likeable: @post1)
      @like2 = create(:like, member:, likeable: @post2)

      expect(member.likes.length).to eq 2
    end

    it 'has location and lat/long fields' do
      member.update(location: 'Greenwich, UK')
      member.location.should eq 'Greenwich, UK'
      member.latitude.round(2).should eq 51.48
      member.longitude.round(2).should eq 0.00
    end

    it 'empties the lat/long if location removed' do
      member.update(location: 'Greenwich, UK')
      member.update(location: '')
      member.location.should eq ''
      member.latitude.should be_nil
      member.longitude.should be_nil
    end

    it 'fails gracefully for unfound locations' do
      member.update(location: 'Tatooine')
      member.location.should eq 'Tatooine'
      member.latitude.should be_nil
      member.longitude.should be_nil
    end
  end

  describe '#first_steps_todo?' do
    subject { member.first_steps_todo? }

    let(:member) { create(:member) }

    it { is_expected.to be true }

    context 'with a planting' do
      before { create(:planting, owner: member) }

      it { is_expected.to be false }
    end

    context 'with a job' do
      before { create(:job, owner: member) }

      it { is_expected.to be false }
    end
  end

  context 'no TOS agreement' do
    let(:member) { build(:no_tos_member) }

    it "refuses to save a member who hasn't agreed to the TOS" do
      member.save.should_not be(true)
    end
  end

  context 'same :login_name' do
    it "does not allow two members with the same login_name" do
      create(:member, login_name: "bob")
      member = build(:member, login_name: "bob")
      member.should_not be_valid
      member.errors[:login_name].should include("has already been taken")
    end

    it "tests uniqueness case-insensitively" do
      create(:member, login_name: "bob")
      member = build(:member, login_name: "BoB")
      member.should_not be_valid
      member.errors[:login_name].should include("has already been taken")
    end
  end

  context 'case sensitivity' do
    it 'preserves case of login name' do
      create(:member, login_name: "BOB")
      Member.find('bob').login_name.should eq 'BOB'
    end
  end

  context 'invalid login names' do
    it "doesn't allow short names" do
      member = build(:invalid_member_shortname)
      member.should_not be_valid
      member.errors[:login_name].should include("should be between 2 and 25 characters long")
    end

    it "doesn't allow really long names" do
      member = build(:invalid_member_longname)
      member.should_not be_valid
      member.errors[:login_name].should include("should be between 2 and 25 characters long")
    end

    it "doesn't allow spaces in names" do
      member = build(:invalid_member_spaces)
      member.should_not be_valid
      member.errors[:login_name].should include("may only include letters, numbers, or underscores")
    end

    it "doesn't allow other chars in names" do
      member = build(:invalid_member_badchars)
      member.should_not be_valid
      member.errors[:login_name].should include("may only include letters, numbers, or underscores")
    end

    it "doesn't allow reserved names" do
      member = build(:invalid_member_badname)
      member.should_not be_valid
      member.errors[:login_name].should include("name is reserved")
    end
  end

  context 'valid login names' do
    it "allows plain alphanumeric chars in names" do
      member = build(:valid_member_alphanumeric)
      member.should be_valid
    end

    it "allows uppercase chars in names" do
      member = build(:valid_member_uppercase)
      member.should be_valid
    end

    it "allows underscores in names" do
      member = build(:valid_member_underscore)
      member.should be_valid
    end
  end

  context 'roles' do
    let(:member) { create(:member) }
    let(:role)   { create(:role)   }

    before do
      member.roles << role
    end

    it 'has a role' do
      member.roles.first.should eq role
      member.role?(:moderator).should be true
    end

    it 'sets up roles in factories' do
      admin = create(:admin_member)
      admin.role?(:admin).should be true
    end

    it 'converts role names properly' do
      # need to make sure spaces get turned to underscores
      role = create(:role, name: "a b c")
      member.roles << role
      member.role?(:a_b_c).should be true
    end
  end

  context 'confirmed scope' do
    before do
      create(:member)
      create(:member)
    end

    it 'sees confirmed members' do
      Member.confirmed.size.should == 2
    end

    it 'ignores unconfirmed members' do
      create(:unconfirmed_member)
      Member.confirmed.size.should == 2
    end
  end

  context 'located scope' do
    # located members must have location, lat, long
    it 'finds members who have locations' do
      london_member = create(:london_member)
      Member.located.should include london_member
    end

    it 'ignores members with blank locations' do
      nowhere_member = create(:member)
      Member.located.should_not include nowhere_member
    end

    it 'ignores members with blank lat/long' do
      london_member = create(:london_member)
      london_member.latitude = nil
      london_member.longitude = nil
      london_member.save(validate: false)
      Member.located.should_not include london_member
    end
  end

  context 'near location' do
    it 'finds nearby members and sorts them' do
      edinburgh_member = create(:edinburgh_member)
      london_member = create(:london_member)
      Member.nearest_to('Greenwich, UK').should eq [london_member, edinburgh_member]
    end

    it 'leaves out members who have been deleted' do
      edinburgh_member = create(:edinburgh_member)
      create(:london_member).discard
      Member.nearest_to('Greenwich, UK').should eq [edinburgh_member]
    end

    it 'returns Member.none when place is blank or un-geocoded' do
      expect(Member.nearest_to('')).to eq Member.none
      expect(Member.nearest_to(nil)).to eq Member.none
    end

    it 'respects the limit parameter' do
      create(:edinburgh_member)
      create(:london_member)
      expect(Member.nearest_to('Greenwich, UK', 1).to_a.size).to eq 1
    end
  end

  context 'harvests' do
    it 'has harvests' do
      member = create(:member)
      harvest = create(:harvest, owner: member)
      member.harvests.should eq [harvest]
    end
  end

  context 'member who followed another member' do
    let(:follower) { create(:member) }
    let(:followed_member) { create(:member) }
    let(:other_member) { create(:member) }

    before do
      @follow = follower.follows.create(follower_id: follower.id, followed_id: followed_member.id)
    end

    context 'already_following' do
      it 'detects that member is already following a member' do
        expect(follower.already_following?(followed_member)).to be true
      end

      it 'detects that member is not already following a member' do
        expect(follower.already_following?(other_member)).to be false
      end
    end

    context 'get_follow' do
      it 'gets the correct follow for a followed member' do
        expect(follower.get_follow(followed_member).id).to eq @follow.id
      end

      it 'returns nil for a member that is not followed' do
        expect(follower.get_follow(other_member)).to be_nil
      end
    end
  end

  context 'member deleted' do
    let(:member) { create(:member) }

    context 'queries a scope' do
      before { member.destroy }

      it { expect(Member.all).not_to include(member) }
      it { expect(Member.confirmed).not_to include(member) }
      it { expect(Member.located).not_to include(member) }
      it { expect(Member.recently_signed_in).not_to include(member) }
      it { expect(Member.recently_joined).not_to include(member) }
      it { expect(Member.has_plantings).not_to include(member) }
    end

    context "deleted admin member" do
      let(:member) { create(:admin_member) }

      before { member.discard }

      context 'crop creator' do
        let!(:crop) { create(:crop, creator: member) }

        it "leaves crops behind, reassigned to cropbot" do
          expect(Crop.all).to include(crop)
        end
      end

      context 'forum owners' do
        let!(:forum) { create(:forum, owner: member) }

        it "leaves forums behind, reassigned to ex_admin" do
          expect(forum.owner).to eq(member)
        end
      end
    end
  end

  describe '#nursery' do
    let(:member) { create(:member) }

    it 'makes a nursery garden' do
      expect(member.nursery!).to have_attributes(nursery: true, owner: member, name: 'Nursery')
    end

    it 'returns the same nursery each time' do
      first = member.nursery!
      expect(member.nursery!).to eq first
    end

    it 'makes only one nursery' do
      2.times { member.nursery! }
      expect(member.gardens.nurseries.count).to eq 1
    end

    it 'does not count the nursery as a second garden' do
      member.nursery!
      expect(member.has_activity?).to be false
    end

    context 'when a garden is already called Nursery' do
      before { create(:garden, owner: member, name: 'Nursery') }

      it 'picks another name' do
        expect(member.nursery!.name).to eq 'Nursery 2'
      end
    end
  end

  describe '#located_place' do
    subject(:place) { member.located_place }

    let(:member) { build(:member, location: 'Wellington, New Zealand', latitude: -41.2887, longitude: 174.7772) }

    it { is_expected.to eq(name: 'Wellington, New Zealand', latitude: -41.2887, longitude: 174.7772) }

    context 'without coordinates' do
      let(:member) { build(:member, location: 'Wellington, New Zealand', latitude: nil, longitude: nil) }

      it { is_expected.to be_nil }
    end

    context 'without a location' do
      let(:member) { build(:member, location: '', latitude: -41.2887, longitude: 174.7772) }

      it { is_expected.to be_nil }
    end
  end

  describe '#ban! and #banned?' do
    let(:member) { create(:member) }

    it 'marks the member as banned' do
      member.ban!
      expect(member.banned?).to be true
    end
  end

  describe '#update_spam_score!' do
    let(:member) { create(:member) }

    context 'when spam score reaches the ban threshold' do
      before do
        allow(UserBehaviourDetectionService).to receive(:score_for).with(member).and_return(75)
      end

      it 'updates the spam score' do
        expect { member.update_spam_score! }.to change { member.reload.spam_score }.to(75)
      end

      it 'bans the member' do
        expect { member.update_spam_score! }.to change { member.reload.banned? }.from(false).to(true)
      end
    end

    context 'when spam score is above the ban threshold' do
      before do
        allow(UserBehaviourDetectionService).to receive(:score_for).with(member).and_return(100)
      end

      it 'updates the spam score' do
        expect { member.update_spam_score! }.to change { member.reload.spam_score }.to(100)
      end

      it 'bans the member' do
        expect { member.update_spam_score! }.to change { member.reload.banned? }.from(false).to(true)
      end
    end

    context 'when spam score is below the ban threshold' do
      before do
        allow(UserBehaviourDetectionService).to receive(:score_for).with(member).and_return(74)
      end

      it 'updates the spam score' do
        expect { member.update_spam_score! }.to change { member.reload.spam_score }.to(74)
      end

      it 'does not ban the member' do
        member.update_spam_score!
        expect(member.reload.banned?).to be false
      end
    end
  end

  describe 'email' do
    it 'stores a blank email as NULL so several members can have none' do
      member = build(:member, email: '  ')

      expect(member.email).to be_nil
    end
  end

  describe '#locale' do
    subject(:member) { build(:member) }

    it 'defaults to nil' do
      expect(member.locale).to be_nil
    end

    it 'persists a valid locale in settings' do
      member.locale = 'es'
      expect(member.settings['locale']).to eq 'es'
    end

    it 'returns the saved locale' do
      member.locale = 'es'
      expect(member.locale).to eq 'es'
    end

    it 'removes locale from settings when set to blank' do
      member.locale = 'es'
      member.locale = ''
      expect(member.settings['locale']).to be_nil
    end

    it 'allows valid locales' do
      member.locale = 'fr'
      expect(member).to be_valid
    end

    it 'rejects unsupported locales' do
      member.settings = { 'locale' => 'invalid_lang' }
      expect(member).not_to be_valid
    end
  end

  describe '#plantings_by_progress' do
    subject(:grouped) { member.plantings_by_progress }

    let(:member) { build(:member) }
    let(:growing) { instance_double(Planting, finish_is_predicatable?: true, progress_state: :growing) }
    let(:harvesting) { instance_double(Planting, finish_is_predicatable?: true, progress_state: :harvesting) }
    let(:late) { instance_double(Planting, finish_is_predicatable?: true, progress_state: :late) }
    let(:super_late) { instance_double(Planting, finish_is_predicatable?: true, progress_state: :super_late) }
    let(:unpredictable) { instance_double(Planting, finish_is_predicatable?: false, progress_state: :growing) }
    let(:plantings) { [growing, harvesting, late, super_late, unpredictable] }

    before { allow(member).to receive_message_chain(:plantings, :active, :annual).and_return(plantings) }

    it { expect(grouped[:others]).to eq [growing] }
    it { expect(grouped[:harvesting]).to eq [harvesting] }
    it { expect(grouped[:late]).to eq [late] }
    it { expect(grouped[:super_late]).to eq [super_late] }
  end

  describe 'asking for the climate of its location' do
    it 'requests the weather cell of a new location' do
      create_located_member('Whangarei, New Zealand', -35.73, 174.32)
      expect(ClimateRequest.pluck(:latitude, :longitude)).to eq [[-35.75, 174.25]]
    end

    it 'requests nothing for a member with no location' do
      create(:member)
      expect(ClimateRequest.count).to eq 0
    end
  end

  describe 'destroying a member whose day was commented on' do
    let(:member) { create(:member) }

    before { create(:comment, commentable: DayUpdate.from_key(DayUpdate.key(member.id, Date.new(2026, 10, 12)))) }

    it 'removes their days' do
      expect { member.destroy }.to change(DayUpdate, :count).by(-1)
    end
  end

  describe 'apps connected with OAuth' do
    let!(:token) { create(:oauth_access_token) }
    let(:member) { described_class.find(token.resource_owner_id) }

    it 'are disconnected when the member is banned' do
      expect { member.ban! }.to change(Doorkeeper::AccessToken, :count).by(-1)
    end

    it 'are disconnected when the member is destroyed' do
      expect { member.destroy }.to change(Doorkeeper::AccessToken, :count).by(-1)
    end
  end

  context 'when the account is deleted' do
    let(:member) { create(:member) }

    before { member.discard }

    it 'is left out' do
      expect(described_class.all).to be_empty
    end

    it 'is there when asked for' do
      expect(described_class.with_discarded).to eq [member]
    end

    context 'when a signup reuses its username' do
      subject(:signup) { build(:member, login_name: member.login_name) }

      it 'rejects the save without a database exception' do
        expect(signup.save).to be false
      end

      it 'reports that the username is taken' do
        signup.valid?

        expect(signup.errors.of_kind?(:login_name, :taken)).to be true
      end

      context 'with different capitalization' do
        subject(:signup) { build(:member, login_name: member.login_name.upcase) }

        it 'reports that the username is taken' do
          signup.valid?

          expect(signup.errors.of_kind?(:login_name, :taken)).to be true
        end
      end
    end

    context 'when another member reuses its username' do
      let(:other_member) { create(:member) }

      it 'rejects the rename' do
        expect(other_member.update(login_name: member.login_name)).to be false
      end
    end
  end
end

# frozen_string_literal: true

require 'rails_helper'

describe GardenCollaborator do
  let(:collaborator) { create(:garden_collaborator) }

  it 'is listed with the garden' do
    expect(collaborator.garden.garden_collaborators).to eq [collaborator]
  end

  context "when the member's account is deleted" do
    before { collaborator.member.discard }

    it 'is left out' do
      expect(collaborator.garden.garden_collaborators).to be_empty
    end
  end
end

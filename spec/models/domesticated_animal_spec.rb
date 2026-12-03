# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimal do
  it 'prevents writes through the temporary stub' do
    expect { described_class.create! }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end

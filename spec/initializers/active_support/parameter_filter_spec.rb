# frozen_string_literal: true

require 'rails_helper'

describe ActiveSupport::ParameterFilter do
  subject(:logged) { described_class.new(Rails.application.config.filter_parameters).filter(params) }

  context 'with what a provider sends back when someone signs in' do
    let(:params) { { 'code' => 'a', 'state' => 'b', 'oauth_token' => 'c', 'oauth_verifier' => 'd' } }

    it 'leaves the values out' do
      expect(logged.values).to all(eq '[FILTERED]')
    end
  end

  context 'with a private message' do
    let(:params) { { 'recipient_id' => '1', 'subject' => 'Seeds', 'body' => 'Hello' } }

    it 'leaves out what it says' do
      expect(logged).to eq('recipient_id' => '1', 'subject' => '[FILTERED]', 'body' => '[FILTERED]')
    end
  end

  context 'with names that only have those words in them' do
    let(:params) { { 'barcode' => '9310072000000', 'planting_code' => 'AB23' } }

    it 'keeps the values' do
      expect(logged).to eq params
    end
  end
end

# frozen_string_literal: true

require 'rails_helper'

describe ActiveStorage::DirectUploadsController do
  it 'has no address to upload to' do
    expect(post: '/rails/active_storage/direct_uploads').not_to be_routable
  end
end

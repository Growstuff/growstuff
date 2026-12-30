# frozen_string_literal: true

require 'rails_helper'

describe IgnoreForwardedHost do
  it 'keeps a forwarded host out of the links the site makes to itself' do
    get new_planting_path, headers: { 'X-Forwarded-Host' => 'evil.example' }
    expect(response.location).to eq 'http://www.example.com/members/sign_in'
  end

  { 'HTTP_X_FORWARDED_HOST' => 'evil.example', 'HTTP_FORWARDED' => 'host=evil.example' }.each do |header, value|
    it "leaves out #{header}" do
      host = described_class.new(->(env) { Rack::Request.new(env).host })
      expect(host.call(Rack::MockRequest.env_for('http://www.example.com/', header => value))).to eq 'www.example.com'
    end
  end
end

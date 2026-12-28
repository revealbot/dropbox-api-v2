# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Token do
  it 'exposes the access token and the seconds until it expires' do
    token = described_class.new('sl.new-token', 14_400)

    expect(token.access_token).to eq('sl.new-token')
    expect(token.expires_in).to eq(14_400)
  end

  it 'does not show the access token when inspected' do
    expect(described_class.new('sl.new-token', 14_400).inspect).not_to include('sl.new-token')
  end

  it 'computes the absolute expiry from a given now' do
    now = Time.utc(2026, 7, 18, 12, 0, 0)

    token = described_class.new('sl.new-token', 14_400, now: now)

    expect(token.expires_at).to eq(Time.utc(2026, 7, 18, 16, 0, 0))
  end

  it 'defaults the expiry to now plus the granted seconds' do
    token = described_class.new('sl.new-token', 14_400)

    expect(token.expires_at).to be_within(5).of(Time.now + 14_400)
  end

  # Dropbox always sends expires_in for a refresh, this only guards a malformed response
  it 'has no expiry when the seconds are missing' do
    token = described_class.new('sl.new-token', nil)

    expect(token.expires_in).to be_nil
    expect(token.expires_at).to be_nil
  end
end

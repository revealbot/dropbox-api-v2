# frozen_string_literal: true

module DropboxApiV2
  # A freshly minted access token together with when it expires, see Client#refresh_token.
  # Access tokens are short lived, expires_in is the seconds Dropbox grants and expires_at
  # the absolute time they run out, computed from now.
  class Token
    attr_reader :access_token, :expires_in, :expires_at

    def initialize(access_token, expires_in, now: Time.now)
      @access_token = access_token
      @expires_in = expires_in
      @expires_at = now + expires_in if expires_in
    end

    # the default output shows the access token, keep it out of logs and error reports
    def inspect
      "#<#{self.class.name} expires_at=#{expires_at.inspect}>"
    end
  end
end

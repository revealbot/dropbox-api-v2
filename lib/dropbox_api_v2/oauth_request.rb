# frozen_string_literal: true

require 'dropbox_api_v2/http_request'

module DropboxApiV2
  # Requests to the oauth2 host. It is not part of the rpc api: the body is form encoded
  # rather than json, and the app credentials authorize it instead of an access token.
  class OAuthRequest < HTTPRequest
    def url
      build_url(DropboxApiV2.config.oauth_base_url)
    end

    def encoding
      :url_encoded
    end
  end
end

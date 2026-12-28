# frozen_string_literal: true

module DropboxApiV2
  class Configuration
    # rpc endpoints
    API_BASE_URL = 'https://api.dropboxapi.com/'
    # download endpoints, they take their arguments in a header
    CONTENT_BASE_URL = 'https://content.dropboxapi.com/'
    OAUTH_BASE_URL = 'https://api.dropbox.com'

    attr_accessor :api_base_url,
                  :content_base_url,
                  :oauth_base_url,
                  :app_key,
                  :app_secret

    def initialize
      @api_base_url = API_BASE_URL
      @content_base_url = CONTENT_BASE_URL
      @oauth_base_url = OAUTH_BASE_URL
    end

    # the default output shows the app secret, keep it out of logs and error reports
    def inspect
      "#<#{self.class.name} api_base_url=#{api_base_url.inspect} " \
        "content_base_url=#{content_base_url.inspect} oauth_base_url=#{oauth_base_url.inspect}>"
    end
  end
end

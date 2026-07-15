# frozen_string_literal: true

module DropboxApiV2
  class Configuration
    # rpc endpoints
    API_BASE_URL = 'https://api.dropboxapi.com/'
    # download endpoints, they take their arguments in a header
    CONTENT_BASE_URL = 'https://content.dropboxapi.com/'

    attr_accessor :api_base_url,
                  :content_base_url

    def initialize
      @api_base_url = API_BASE_URL
      @content_base_url = CONTENT_BASE_URL
    end
  end
end

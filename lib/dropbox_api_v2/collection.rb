# frozen_string_literal: true

require 'dropbox_api_v2/entry'

module DropboxApiV2
  # A single page of a folder listing.
  class Collection < Array
    # feed it to Client#list_folder_continue to fetch the next page
    attr_reader :cursor

    def initialize(response)
      body = response.parsed_body

      @cursor = body['cursor']
      @more = body.fetch('has_more', false)

      super(body.fetch('entries', []).map { |entry| Entry.build(entry) })
    end

    def more?
      @more
    end
  end
end

# frozen_string_literal: true

require 'uri'

module DropboxApiV2
  # Turns a shared link into a direct content url that redirects to dl.dropboxusercontent.com.
  class MediaUrl
    RAW = 'raw'
    DOWNLOAD = 'dl'
    FLAGS = [RAW, DOWNLOAD].freeze

    class << self
      def raw(url)
        new(url).raw
      end

      def download(url)
        new(url).download
      end
    end

    attr_reader :url

    def initialize(url)
      @url = url
    end

    # renders or streams the file inline
    def raw
      with_flag(RAW)
    end

    # forces the browser to download the file
    def download
      with_flag(DOWNLOAD)
    end

    private

    # dl takes precedence over raw when both are present, so any flag the link already
    # carries is dropped first. Every other param is kept, rlkey and st authorize the link.
    def with_flag(flag)
      uri = URI.parse(url)
      params = URI.decode_www_form(uri.query.to_s).reject { |key, _| FLAGS.include?(key) }
      uri.query = URI.encode_www_form(params.push([flag, '1']))
      uri.to_s
    end
  end
end

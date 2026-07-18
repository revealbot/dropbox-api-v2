# frozen_string_literal: true

module DropboxApiV2
  # Classifies a file into a coarse type from its extension. Dropbox exposes no mime type,
  # so the name is all there is to go on.
  module FileType
    IMAGE = 'image'
    VIDEO = 'video'
    OTHER = 'other'

    IMAGE_EXTENSIONS = %w[jpg jpeg png gif webp bmp tiff tif heic heif svg avif].freeze
    VIDEO_EXTENSIONS = %w[mov mp4 m4v avi mkv webm wmv flv mpg mpeg 3gp 3g2 ogv].freeze

    module_function

    def of(name)
      extension = File.extname(name.to_s).delete_prefix('.').downcase

      return IMAGE if IMAGE_EXTENSIONS.include?(extension)
      return VIDEO if VIDEO_EXTENSIONS.include?(extension)

      OTHER
    end
  end
end

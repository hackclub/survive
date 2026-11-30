# After an image is uploaded, re-save it without EXIF/GPS metadata (see ImageMetadata).
module StripsImageMetadata
  extend ActiveSupport::Concern

  class_methods do
    def strips_image_metadata(name)
      after_commit(if: -> { attachment_changes[name.to_s].present? }) do
        StripImageMetadataJob.perform_later(self.class.name, id)
      end
    end
  end
end

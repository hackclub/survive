require "vips"

# Uploaded photos can carry EXIF, XMP or IPTC metadata, including where they were taken.
# Everything we store lives in a public bucket, so uploads are re-saved without it.
module ImageMetadata
  module_function

  METADATA_FIELDS = %w[exif-data xmp-data iptc-data].freeze
  FORMATS = { "image/jpeg" => ".jpg", "image/png" => ".png", "image/webp" => ".webp" }.freeze

  # Swaps the attachment for a clean copy if it has any metadata. Returns true if it did.
  def strip!(record, name)
    attachment = record.public_send(name)
    return false unless attachment.attached?

    blob = attachment.blob
    extension = FORMATS[blob.content_type]
    return false if extension.nil?

    blob.open do |file|
      image = Vips::Image.new_from_file(file.path, access: :sequential)
      return false if (image.get_fields & METADATA_FIELDS).empty?

      Tempfile.create([ "clean", extension ]) do |clean|
        image.write_to_file(clean.path, strip: true)
        attachment.attach(io: File.open(clean.path), filename: blob.filename.to_s, content_type: blob.content_type)
      end
    end
    true
  end
end

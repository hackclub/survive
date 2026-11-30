module ImageUrl
  module_function

  # Where the browser should load an uploaded image from. On the public R2 bucket that is a
  # direct link to the resized copy, so images never queue behind page requests in Rails.
  # Until that copy exists (and off R2), Rails makes it on first request and redirects. The
  # original upload is never linked: it's full size and may still carry metadata.
  def for(attachment, variant_name)
    return nil unless attachment.attached?

    variant = attachment.variant(variant_name)
    return variant.url if attachment.blob.service.public? && variant.key.present?

    Rails.application.routes.url_helpers.rails_representation_path(variant, only_path: true)
  end
end

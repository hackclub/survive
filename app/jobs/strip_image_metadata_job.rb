class StripImageMetadataJob < ApplicationJob
  queue_as :default
  discard_on ActiveRecord::RecordNotFound

  ALLOWED = { "Project" => :banner, "ShopItem" => :image, "GalleryImage" => :image }.freeze

  def perform(class_name, id)
    name = ALLOWED.fetch(class_name)
    ImageMetadata.strip!(class_name.constantize.find(id), name)
  end
end

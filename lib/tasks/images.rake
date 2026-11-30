namespace :images do
  desc "Make the resized card copy for project banners and shop item images uploaded before card copies existed"
  task preprocess: :environment do
    [ [ Project, :banner ], [ ShopItem, :image ] ].each do |model, name|
      model.joins(:"#{name}_attachment").find_each do |record|
        record.public_send(name).variant(:card).processed
        print "."
      rescue StandardError => e
        puts "\n#{model.name} ##{record.id}: #{e.class}: #{e.message}"
      end
    end
    puts "\ndone"
  end

  desc "Re-save uploaded images without EXIF/GPS metadata, remake their resized copies, and delete the old copies"
  task strip_metadata: :environment do
    [ [ Project, :banner, :card ], [ ShopItem, :image, :card ], [ GalleryImage, :image, :carousel ] ].each do |model, name, variant_name|
      model.joins(:"#{name}_attachment").find_each do |record|
        stripped = ImageMetadata.strip!(record, name)
        attachment = record.reload.public_send(name)
        current = attachment.variant(variant_name).variation.digest
        attachment.blob.variant_records.where.not(variation_digest: current).find_each do |old|
          old.image.purge
          old.destroy
        end
        attachment.variant(variant_name).processed
        print(stripped ? "s" : ".")
      rescue StandardError => e
        puts "\n#{model.name} ##{record.id}: #{e.class}: #{e.message}"
      end
    end
    puts "\ndone (s = metadata removed)"
  end
end

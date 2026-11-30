require "test_helper"

class SecurityTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "only a superadmin can give or take admin roles" do
    admin = build_maker(roles: [ "admin" ])
    superadmin = build_maker(roles: [ "superadmin" ])
    maker = build_maker

    assert admin.can_set_roles?(maker, [ "reviewer", "fulfiller" ])
    assert_not admin.can_set_roles?(maker, [ "admin" ])
    assert_not admin.can_set_roles?(admin, [ "admin", "superadmin" ]), "no self-promotion"
    assert_not admin.can_set_roles?(superadmin, []), "can't demote a superadmin"
    assert admin.can_set_roles?(admin, [ "admin", "reviewer" ]), "keeping your own admin is fine"
    assert superadmin.can_set_roles?(maker, [ "admin" ])
  end

  test "uploaded photos lose their EXIF and GPS data" do
    project = build_project(build_maker)
    project.banner.attach(io: file_fixture("with_gps.jpg").open, filename: "trip.jpg", content_type: "image/jpeg")
    project.banner.blob.open { |f| assert_includes Vips::Image.new_from_file(f.path).get_fields, "exif-data" }

    assert ImageMetadata.strip!(project, :banner)

    project.reload.banner.blob.open do |f|
      assert_empty Vips::Image.new_from_file(f.path).get_fields & ImageMetadata::METADATA_FIELDS
    end
    assert_not ImageMetadata.strip!(project, :banner), "already clean, nothing to do"
  end

  test "an upload queues the metadata clean-up" do
    project = build_project(build_maker)

    assert_enqueued_with(job: StripImageMetadataJob, args: [ "Project", project.id ]) do
      project.banner.attach(io: file_fixture("with_gps.jpg").open, filename: "trip.jpg", content_type: "image/jpeg")
    end
  end

  test "resized copies are saved without metadata" do
    project = build_project(build_maker)
    project.banner.attach(io: file_fixture("with_gps.jpg").open, filename: "trip.jpg", content_type: "image/jpeg")

    card = project.banner.variant(:card).processed
    card.image.blob.open do |f|
      assert_empty Vips::Image.new_from_file(f.path).get_fields & ImageMetadata::METADATA_FIELDS
    end
  end
end

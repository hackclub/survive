require "test_helper"

class PublicExposureTest < ActionDispatch::IntegrationTest
  setup do
    host! "survive.hackclub.com" if Rails.application.config.hosts.any?
    organiser = build_maker
    @hike = HikeGrant.create!(name: "Ridge", trail: "Ridge Track", region: "Oslo", meeting_point: "Behind the library",
      starts_at: 1.week.from_now, budget_cents: 1_000, status: :approved, visibility: :public, created_by: organiser,
      latitude: 59.913868, longitude: 10.752245)
  end

  def page_props
    version = InertiaRails.configuration.version
    version = version.call if version.respond_to?(:call)
    get "/hike_grants", headers: { "X-Inertia" => "true", "X-Inertia-Version" => version.to_s,
      "User-Agent" => "Mozilla/5.0 (Macintosh) Chrome/130.0 Safari/537.36" }
    assert_response :success
    JSON.parse(response.body)["props"]
  end

  test "signed-out visitors see roughly where a hike is, not where to meet or who's running it" do
    props = page_props
    hike = props["publicHikes"].find { |h| h["id"] == @hike.id }

    assert_nil hike["meetingPoint"]
    assert_nil hike["organiser"]
    assert_equal 59.9, hike["latitude"]
    assert_equal 10.8, hike["longitude"]
    assert_equal [ 59.9 ], props["mapHikes"].map { |h| h["latitude"] }
    assert_not_includes response.body, "Behind the library"
  end

  test "pending hikes stay off the public map" do
    @hike.update!(status: :pending)

    assert_empty page_props["mapHikes"]
  end

  test "browser direct uploads into storage are switched off" do
    post "/rails/active_storage/direct_uploads", params: { blob: { filename: "x.html", byte_size: 4, checksum: "x", content_type: "text/html" } }

    assert_response :not_found
    assert_equal 0, ActiveStorage::Blob.count
  end
end

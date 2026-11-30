require "test_helper"

class HikePrivacyTest < ActionDispatch::IntegrationTest
  UA = "Mozilla/5.0 (Macintosh) Chrome/130.0 Safari/537.36".freeze

  setup do
    host! "survive.hackclub.com" if Rails.application.config.hosts.any?
    @organiser = build_maker(display_name: "Organiser")
    @hiker = build_maker(display_name: "Hiker", email: "hiker-secret@example.test")
    @requester = build_maker(display_name: "Requester", email: "requester-secret@example.test")
    @stranger = build_maker(display_name: "Stranger")
    @hike = HikeGrant.create!(name: "Ridge", trail: "Ridge Track", region: "Oslo", meeting_point: "Library",
      starts_at: 1.week.from_now, budget_cents: 1_000, status: :approved, visibility: :public, created_by: @organiser,
      latitude: 59.91, longitude: 10.75)
    @hike.participants.create!(user: @organiser, allocation_cents: 500, membership_status: :approved)
    @hike.participants.create!(user: @hiker, allocation_cents: 500, membership_status: :approved)
    @hike.participants.create!(user: @requester, allocation_cents: 1, membership_status: :pending)

    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:hack_club] = OmniAuth::AuthHash.new(provider: "hack_club", uid: "x", credentials: { token: "t" })
    @original_exchange = User.method(:exchange_hca_token)
  end

  teardown do
    original = @original_exchange
    User.define_singleton_method(:exchange_hca_token) { |token| original.call(token) }
    OmniAuth.config.test_mode = false
  end

  def sign_in(user)
    User.define_singleton_method(:exchange_hca_token) { |_token| user }
    get "/auth/hack_club/callback", headers: { "User-Agent" => UA }
    assert_equal user.id, session[:user_id]
  end

  def my_hike
    version = InertiaRails.configuration.version
    version = version.call if version.respond_to?(:call)
    get "/hike_grants", headers: { "X-Inertia" => "true", "X-Inertia-Version" => version.to_s, "User-Agent" => UA }
    assert_response :success
    [ JSON.parse(response.body)["props"]["grants"].find { |g| g["id"] == @hike.id }, response.body ]
  end

  test "someone who has only asked to join sees nothing about the other hikers" do
    sign_in(@stranger)
    @hike.participants.create!(user: @stranger, allocation_cents: 1, membership_status: :pending)

    grant, body = my_hike

    assert_empty grant["participants"]
    assert_empty grant["joinRequests"]
    assert_empty grant["contributors"]
    assert_not_includes body, "hiker-secret@example.test"
    assert_not_includes body, "requester-secret@example.test"
    assert_not_includes body, "Requester"
  end

  test "an approved hiker sees names and their own share, but not other shares or requests" do
    sign_in(@hiker)

    grant, body = my_hike

    assert_equal %w[Hiker Organiser], grant["participants"].map { |p| p["name"] }.sort
    assert_equal [ 500 ], grant["participants"].filter_map { |p| p["allocationCents"] }
    assert_empty grant["joinRequests"]
    assert_not_includes body, "requester-secret@example.test"
    assert_not_includes body, @organiser.email
  end

  test "the organiser sees shares and requests, still without emails" do
    sign_in(@organiser)

    grant, body = my_hike

    assert_equal [ 500, 500 ], grant["participants"].map { |p| p["allocationCents"] }
    assert_equal [ "Requester" ], grant["joinRequests"].map { |p| p["name"] }
    assert_not_includes body, "secret@example.test"
  end
end

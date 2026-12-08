require "test_helper"

class HcaRefreshTest < ActiveSupport::TestCase
  IDENTITY = {
    "first_name" => "Fluci", "last_name" => "Maker", "slack_id" => "U123",
    "birthday" => "2010-05-04",
    "addresses" => [ { "line_1" => "1 Fjord Rd", "city" => "Oslo", "country" => "NO", "postal_code" => "0150" } ]
  }.freeze

  setup do
    @user = build_maker
    @user.update_columns(first_name: nil, last_name: nil, slack_id: "", birthday: nil, address_line1: nil,
      city: nil, country: nil, postal_code: nil)
    @user.define_singleton_method(:hca_token) { "token" }
    @original = HcaService.method(:identity)
  end

  teardown do
    original = @original
    HcaService.define_singleton_method(:identity) { |token| original.call(token) }
  end

  def stub_identity(value)
    HcaService.define_singleton_method(:identity) { |_token| value }
  end

  test "pulling from Hack Club Auth fills in everything the details check needs" do
    stub_identity(IDENTITY)

    assert @user.refresh_from_hca!
    @user.reload
    assert_equal [ "Fluci", "Maker", "U123", "Oslo", "0150" ], [ @user.first_name, @user.last_name, @user.slack_id, @user.city, @user.postal_code ]
    assert_equal Date.new(2010, 5, 4), @user.birthday

    result = SurviveChecks::MakerIdentityComplete.call(SurviveChecks::Context.new(project: build_project(@user)))
    assert_equal "pass", result.verdict_value
  end

  test "a dead token reports failure and changes nothing" do
    stub_identity({})

    assert_not @user.refresh_from_hca!
    assert_nil @user.reload.city
  end

  test "the details message says where to fix it" do
    result = SurviveChecks::MakerIdentityComplete.call(SurviveChecks::Context.new(project: build_project(@user)))

    assert_match "Account page", result.reasoning
  end
end

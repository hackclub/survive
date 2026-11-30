module SurviveChecks
  class MakerIdentityComplete < Base
    REQUIRED = {
      first_name: "first name",
      last_name: "last name",
      email: "email",
      slack_id: "Slack account",
      birthday: "date of birth",
      address_line1: "address",
      city: "city",
      country: "country",
      postal_code: "postcode"
    }.freeze

    def self.label
      "Your details"
    end

    def call
      missing = REQUIRED.filter_map { |field, label| label if maker.public_send(field).blank? }
      return pass("Everything a grant needs is on file.") if missing.empty?

      fail!("We don't have your #{missing.to_sentence} yet. Add #{missing.one? ? "it" : "them"} on your Account page, " \
        "or at auth.hackclub.com and then press \"Pull from Hack Club Auth\" below.")
    end
  end
end

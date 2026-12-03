module Airtable
  # Maps an approved review onto the Hack Club YSWS "Project Submission" template.
  # Only writable input fields belong here: never formula, "Automation - *" or "Loops - *" fields.
  class Submission
    TEST_BANNER = "TEST SUBMISSION, not a real project. Do not submit to Unified YSWS; delete this row after checking.".freeze

    def self.fields(review)
      new(review).fields
    end

    attr_reader :review, :project, :maker

    def initialize(review)
      @review = review
      @project = review.project
      @maker = @project.user
    end

    def fields
      {
        "Code URL" => project.repo_link,
        "Playable URL" => project.demo_link,
        "First Name" => maker.first_name,
        "Last Name" => maker.last_name,
        "Email" => maker.email,
        "Screenshot" => screenshot,
        "Description" => description,
        "GitHub Username" => github_username,
        "Address (Line 1)" => maker.address_line1,
        "Address (Line 2)" => maker.address_line2,
        "City" => maker.city,
        "State / Province" => maker.state,
        "Country" => maker.country,
        "ZIP / Postal Code" => maker.postal_code,
        "Birthday" => maker.birthday&.iso8601,
        "Optional - Override Hours Spent" => hours
      }.compact_blank.merge(justification_fields)
    end

    def hours
      minutes = review.net_approved_minutes
      minutes && (minutes / 60.0).round(2)
    end

    private

    def description
      text = project.description.to_s.strip
      review.test_submission? ? "[#{TEST_BANNER}]\n\n#{text}" : text
    end

    def screenshot
      url = PublicUrl.for_attachment(project.banner)
      url ? [ { "url" => url } ] : nil
    end

    def github_username
      match = project.repo_link.to_s.match(%r{\Ahttps?://(?:www\.)?github\.com/([A-Za-z0-9-]+)(?:/|\z)}i)
      match && match[1]
    end

    # Ari's per-ship justification (hackclub/ari outbound docs) goes into the matching template boxes.
    # "Optional - Override Hours Spent Justification" stays empty on purpose: anything in it replaces
    # every Justification box, so Airtable's unified justification is built from the boxes below.
    # Every key is always sent, blank as nil, so a resend clears anything that no longer applies.
    def justification_fields
      {
        "Optional - Override Hours Spent Justification" => nil,
        "Justification - Hackatime Project Name(s) + Date Range(s)" => ari_text("hackatime_projects") || hackatime_fallback,
        "Justification - Submitter Hackatime ID" => ari_text("hackatime_user_id") || maker.hackatime_uid.presence,
        "Justification - Lapse Links, comma-separated" => ari_text("lapse_links"),
        "Justification - Specific Technical Features" => ari_text("technical_features"),
        "Justification - Deflation Justification" => deflation,
        "Justification - Additional Justification" => additional
      }
    end

    def ari_justification
      value = review.justification
      value = JSON.parse(value) if value.is_a?(String)
      value.is_a?(Hash) ? value : {}
    rescue JSON::ParserError
      {}
    end

    def ari_text(key)
      ari_justification[key].to_s.strip.presence
    end

    def hackatime_names
      project.hackatime_projects.order(:name).pluck(:name)
    end

    # Same "name M/D/YYYY-M/D/YYYY" shape Ari and the template use, for reviews Ari sent without it.
    def hackatime_fallback
      names = hackatime_names
      return nil if names.empty?

      from = project.created_at.to_date
      to = (review.decided_at || Time.current).to_date
      names.map { |name| "#{name} #{us_date(from)}-#{us_date(to)}" }.join(", ")
    end

    def us_date(date)
      "#{date.month}/#{date.day}/#{date.year}"
    end

    def deflation
      lines = [ ari_text("deflation_reason") ]
      if review.final_review&.deducted?
        lines << "Final review took off a further #{review.final_review.deduction_minutes} minutes."
      end
      lines.compact.join("\n\n").presence
    end

    # Older Ari reviews sent these instead of technical_features; keep them rather than drop them.
    LEGACY_KEYS = {
      "additional_justification" => nil,
      "hours_reasoning" => "Hours reasoning",
      "time_evidence" => "Time evidence",
      "supporting_evidence" => "Supporting evidence"
    }.freeze

    def additional
      lines = []
      lines << TEST_BANNER if review.test_submission?
      lines << "Approved in Ari by #{reviewer} for #{format('%.2f', hours)} hours" \
        "#{" (#{review.round.ordinalize} ship)" if review.round > 1}." if hours
      LEGACY_KEYS.each do |key, label|
        text = ari_text(key)
        lines << (label ? "#{label}: #{text}" : text) if text
      end
      lines.join("\n\n").presence
    end

    def reviewer
      review.ari_reviewer_email.presence ||
        (review.ari_reviewer_slack_id.present? ? "Slack #{review.ari_reviewer_slack_id}" : "the Ari review team")
    end
  end
end

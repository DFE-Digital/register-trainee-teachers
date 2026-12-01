# frozen_string_literal: true

class Progress
  include StoreModel::Model

  STATUSES = {
    incomplete: "incomplete",
    in_progress_valid: "in_progress_valid",
    in_progress_invalid: "in_progress_invalid",
    review: "review",
    completed: "completed",
  }.freeze

  attribute :personal_details, :boolean, default: false
  attribute :contact_details, :boolean, default: false
  attribute :degrees, :boolean, default: false
  attribute :placements, :boolean, default: false
  attribute :diversity, :boolean, default: false
  attribute :course_details, :boolean, default: false
  attribute :training_details, :boolean, default: false
  attribute :trainee_start_status, :boolean, default: false
  attribute :trainee_data, :boolean, default: false
  attribute :schools, :boolean, default: false
  attribute :funding, :boolean, default: false
  attribute :iqts_country, :boolean, default: false

  # Soft recheck: funding depends on degree / employing school and that detail changed.
  # Cleared when the funding section is marked complete again.
  attribute :funding_recheck_degree, :boolean, default: false
  attribute :funding_recheck_employing_school, :boolean, default: false

  # Hard reset reason after route / subject / academic year change: "route", "subject", "academic_year".
  attribute :funding_removed_reason, :string

  def funding_recheck_changes
    [
      (:degree if funding_recheck_degree),
      (:employing_school if funding_recheck_employing_school),
    ].compact
  end

  def clear_funding_recheck
    self.funding_recheck_degree = false
    self.funding_recheck_employing_school = false
    self.funding_removed_reason = nil
  end
end

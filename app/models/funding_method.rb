# frozen_string_literal: true

# == Schema Information
#
# Table name: funding_methods
#
#  id                       :bigint           not null, primary key
#  amount                   :integer
#  availability             :integer          default(0), not null
#  degree_relevance         :integer
#  education_phase          :integer
#  eligible_qualifications  :string           default([]), not null, is an Array
#  funding_method           :string
#  funding_type             :integer
#  policy_clarifications    :jsonb            not null
#  reference_number         :integer
#  school_disadvantage      :integer
#  student_finance_required :boolean
#  training_route           :string           not null
#  training_year            :integer
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  academic_cycle_id        :bigint
#
# Indexes
#
#  idx_on_academic_cycle_id_reference_number_51dbb7359c  (academic_cycle_id,reference_number) UNIQUE
#  index_funding_methods_on_academic_cycle_id            (academic_cycle_id)
#
# Foreign Keys
#
#  fk_rails_...  (academic_cycle_id => academic_cycles.id)
#
class FundingMethod < ApplicationRecord
  belongs_to :academic_cycle

  has_many :funding_method_subjects, inverse_of: :funding_method, dependent: :destroy
  has_many :allocation_subjects, through: :funding_method_subjects, inverse_of: :funding_methods

  validates :training_route, presence: true, inclusion: { in: TRAINING_ROUTE_ENUMS.values }
  validates :amount, presence: true, if: :available?
  validates :amount, absence: true, if: :not_available?

  enum :funding_type, FUNDING_TYPES

  before_create :assign_reference_number

  # The human "IFR" reference: IFR + the cycle's 2-digit start year + the stored
  # per-cycle sequence (e.g. IFR27001). Stable once assigned.
  def reference
    return if reference_number.blank? || academic_cycle.nil?

    format("IFR%02d%03d", academic_cycle.start_year % 100, reference_number)
  end

  # Split-amount bursaries where the amount depends on whether the trainee's
  # degree is relevant to the course subject. Nil = the amount applies
  # regardless of degree relevance (the common case). See the relevant-degree
  # bursary proposal.
  enum :degree_relevance, { relevant: 0, unrelated: 1 }, prefix: :degree

  # Split-amount funding where the amount depends on whether the employing
  # school is a disadvantaged/special school. Nil = the amount applies
  # regardless of the school (the common case). Composes with degree_relevance:
  # a record may be split on both axes.
  enum :school_disadvantage, { disadvantaged: 0, non_disadvantaged: 1 }, prefix: :school

  # A record can say the funding type isn't available for its criterion, for
  # example no bursary for an unrelated degree. Those records have no amount.
  enum :availability, { available: 0, not_available: 1 }

  # "Bursary not available", "Scholarship not available" or "Grant not available".
  def self.not_available_label(funding_type)
    "#{funding_type.to_s.humanize} not available"
  end

  def not_available_label = self.class.not_available_label(funding_type)

  # The qualifications that make trainees eligible for a postgraduate bursary
  # or scholarship, as offered on the Add funding wizard.
  QUALIFICATION_LABELS = {
    "degree_first_to_2_2" => "1st, 2:1 or 2:2 undergraduate degree",
    "degree_first_or_2_1" => "1st or 2:1 undergraduate degree",
    "masters" => "Master’s degree",
    "phd" => "PhD",
    "degree_2_2_with_experience" => "2:2 undergraduate degree with significant relevant experience",
  }.freeze

  QUALIFICATIONS_BY_FUNDING_TYPE = {
    "bursary" => %w[degree_first_to_2_2 masters phd],
    "scholarship" => %w[degree_first_or_2_1 masters phd degree_2_2_with_experience],
  }.freeze

  QUALIFICATION_HINTS = { "degree_2_2_with_experience" => "In exceptional circumstances only." }.freeze

  # The school phase the funding is for. Early years routes are Not applicable.
  enum :education_phase, { primary: 0, secondary: 1, both: 2, not_applicable: 3 }, prefix: true

  # The answer an admin gives on Add funding when policy hasn't settled a
  # question yet. The record keeps what needs clarifying for each open question
  # in policy_clarifications, and the year can't be signed off until each one
  # is answered.
  POLICY_CLARIFICATION = "policy_clarification"
  CLARIFIABLE_QUESTIONS = %w[education_phase student_finance].freeze

  scope :needing_policy_clarification, -> { where("funding_methods.policy_clarifications <> '{}'::jsonb") }

  validate :eligible_qualifications_known
  validate :policy_clarifications_known

  def self.qualification_codes(funding_type) = QUALIFICATIONS_BY_FUNDING_TYPE.fetch(funding_type.to_s, [])

  def self.qualification_label(code) = QUALIFICATION_LABELS[code.to_s]

  def eligible_qualification_labels
    eligible_qualifications.filter_map { |code| self.class.qualification_label(code) }
  end

  def policy_clarification_required? = policy_clarifications.present?

  def policy_clarification_for(question) = policy_clarifications[question.to_s]

  def open_policy_questions = CLARIFIABLE_QUESTIONS & policy_clarifications.keys

private

  def eligible_qualifications_known
    unknown = Array(eligible_qualifications) - QUALIFICATION_LABELS.keys
    errors.add(:eligible_qualifications, :inclusion) if unknown.any?
  end

  def policy_clarifications_known
    return if policy_clarifications.is_a?(Hash) &&
      (policy_clarifications.keys - CLARIFIABLE_QUESTIONS).empty? &&
      policy_clarifications.values.all? { |note| note.is_a?(String) && note.strip.present? }

    errors.add(:policy_clarifications, :invalid)
  end

  # Next sequence within the academic cycle (max + 1), so numbers never reuse
  # after a delete. Assigned to seeded, wizard-created and factory records alike.
  def assign_reference_number
    return if reference_number.present? || academic_cycle.nil?

    max = academic_cycle.funding_methods.maximum(:reference_number) || 0
    self.reference_number = max + 1
  end
end

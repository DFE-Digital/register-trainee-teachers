# frozen_string_literal: true

class FundingManager
  BURSARY_TIER_AMOUNTS = {
    tier_one: 5_000,
    tier_two: 4_000,
    tier_three: 2_000,
  }.with_indifferent_access.freeze

  def initialize(trainee)
    @trainee = trainee
    @allocation_subject = trainee.course_allocation_subject
    @academic_cycle = trainee.start_academic_cycle
  end

  def applicable_available_funding
    if can_apply_for_tiered_bursary?
      :grant_and_tiered_bursary
    elsif can_apply_for_grant?
      :grant
    else
      :non_tiered_bursary
    end
  end

  def bursary_amount
    if bursary_tier.present?
      BURSARY_TIER_AMOUNTS[bursary_tier]
    else
      available_bursary_amount
    end
  end

  def scholarship_amount
    available_amount(:scholarship)
  end

  def grant_amount
    available_amount(:grant)
  end

  def can_apply_for_funding_type?
    can_apply_for_bursary? || can_apply_for_scholarship? || can_apply_for_grant?
  end

  def can_apply_for_bursary?
    can_apply_for_tiered_bursary? || available_bursary_amount.present?
  end

  def can_apply_for_tiered_bursary? = trainee.early_years_postgrad?

  def can_apply_for_scholarship?
    scholarship_amount.present?
  end

  def can_apply_for_grant?
    grant_amount.present?
  end

  def funding_available?
    Rails.cache.fetch("FundingManager.funding_available?/#{training_route}/#{academic_cycle&.id}", expires_in: 1.day) do
      funding_methods = academic_cycle.nil? ? FundingMethod.all : academic_cycle.funding_methods
      funding_methods.includes(:funding_method_subjects)
                    .where.not(funding_method_subjects: { id: nil })
                    .where(training_route:).present?
    end
  end

  def allocation_subject_name
    allocation_subject&.name
  end

  def funding_guidance_url
    academic_year = academic_cycle.label.parameterize
    key = trainee.early_years_route? ? :early_years_guidance_url : :guidance_url
    I18n.t("views.forms.funding.bursaries.#{key}", academic_year:)
  end

  def funding_guidance_link_text
    "#{academic_cycle.label} (opens a new tab)"
  end

  # Why the amount applies, when it depends on the degree:
  # { key: :relevant, degree: "Mathematics" }, { key: :not_relevant, degrees: [...] }, or nil.
  def degree_explanation
    return unless explanations_shown? && split_by?(:degree_relevance)

    case degree_relevance.answer
    when :relevant then { key: :relevant, degree: degree_relevance.relevant_degree_subject }
    when :unrelated then { key: :not_relevant, degrees: degree_relevance.degree_subjects }
    end
  end

  # Why the amount applies, when it depends on the employing school:
  # { key: :listed or :not_listed, school: "Name (URN 123456)" }, or nil.
  def employing_school_explanation
    return unless explanations_shown? && split_by?(:school_disadvantage)

    case school_designation.answer
    when :disadvantaged then { key: :listed, school: school_designation.school_label }
    when :non_disadvantaged then { key: :not_listed, school: school_designation.school_label }
    end
  end

  DEPENDS_ON_COLUMNS = { degree: :degree_relevance, employing_school: :school_disadvantage }.freeze

  # Whether the trainee's funding records (route, subject and year) depend on
  # the degree or the employing school, so a change to it needs funding checking again.
  def funding_depends_on?(detail)
    return false unless allocation_subject && academic_cycle

    split_by?(DEPENDS_ON_COLUMNS.fetch(detail.to_sym))
  end

  # What must be completed before Funding can be marked complete when amounts
  # depend on degree relevance or the employing school.
  # Returns reason symbols: :degree_missing, :degree_incomplete,
  # :employing_school_missing, :employing_school_not_applicable (degree first).
  def funding_prerequisites
    return [] unless allocation_subject && academic_cycle

    [
      degree_prerequisite,
      employing_school_prerequisite,
    ].compact
  end

  # BA copy key for the ErrorSummary / FormValidator: :both when degree and school
  # are both outstanding, otherwise the single reason.
  def funding_prerequisite_message_key
    reasons = funding_prerequisites
    return if reasons.empty?

    degree = reasons.find { |reason| reason.to_s.start_with?("degree") }
    school = reasons.find { |reason| reason.to_s.start_with?("employing_school") }
    return :both if degree && school

    reasons.first
  end

  def funding_prerequisite_message
    key = funding_prerequisite_message_key
    return if key.blank?

    I18n.t("views.forms.funding.prerequisites.#{key}")
  end

private

  attr_reader :trainee, :academic_cycle, :allocation_subject

  delegate :training_route, :course_subject_one, :bursary_tier, to: :trainee

  def degree_prerequisite
    return if trainee.early_years_route?
    return unless trainee.requires_degree? && funding_depends_on?(:degree)

    if !degree_recorded?
      :degree_missing
    elsif !trainee.progress.degrees
      :degree_incomplete
    end
  end

  def employing_school_prerequisite
    return if trainee.early_years_route?
    return unless trainee.requires_employing_school? && funding_depends_on?(:employing_school)

    if trainee.employing_school_not_applicable?
      :employing_school_not_applicable
    elsif !trainee.employing_school_recorded?
      :employing_school_missing
    end
  end

  def degree_recorded?
    trainee.degrees.any? { |degree| degree.subject.present? || degree.subject_uuid.present? }
  end

  def available_bursary_amount
    available_amount(:bursary)
  end

  def available_amount(funding_type)
    return unless allocation_subject && academic_cycle

    @available_amounts ||= {}
    return @available_amounts[funding_type] if @available_amounts.key?(funding_type)

    # Records that fit the trainee's degree and employing school. While either
    # isn't known, the highest matching amount ("up to").
    @available_amounts[funding_type] = matching_funding_methods(funding_type).filter_map(&:amount).max
  end

  def matching_funding_methods(funding_type)
    @matching_funding_methods ||= {}
    @matching_funding_methods[funding_type.to_s] ||= allocation_subject.funding_methods
      .where(training_route:, funding_type:, academic_cycle:)
      .select { |funding_method| degree_relevance.matches?(funding_method) && school_designation.matches?(funding_method) }
  end

  def explanations_shown?
    allocation_subject && academic_cycle && !trainee.early_years_route?
  end

  def split_by?(column)
    @split_by ||= {}
    return @split_by[column] if @split_by.key?(column)

    @split_by[column] = allocation_subject.funding_methods
      .where(training_route:, academic_cycle:)
      .where.not(column => nil)
      .exists?
  end

  def degree_relevance
    @degree_relevance ||= ::Funding::DegreeRelevance.new(trainee, academic_cycle:, allocation_subject:)
  end

  def school_designation
    @school_designation ||= ::Funding::SchoolDesignation.new(trainee, academic_cycle:)
  end
end

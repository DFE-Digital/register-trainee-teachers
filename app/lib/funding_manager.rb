# frozen_string_literal: true

class FundingManager
  BURSARY_TIER_AMOUNTS = {
    tier_one: 5_000,
    tier_two: 4_000,
    tier_three: 2_000,
  }.with_indifferent_access.freeze

  GRANT_ROUTES = TRAINING_ROUTE_ENUMS.values_at(
    :school_direct_salaried,
    :pg_teaching_apprenticeship,
  ).freeze

  NON_EARLY_YEARS_NO_FUNDING_ROUTES = TRAINING_ROUTE_ENUMS.values_at(
    :assessment_only,
    :iqts,
    :hpitt_postgrad,
    :teach_learn_change,
  ).freeze

  EARLY_YEARS_NO_FUNDING_ROUTES = TRAINING_ROUTE_ENUMS.values_at(
    :early_years_assessment_only,
    :early_years_undergrad,
  ).freeze

  NO_FUNDING_CONTENT_KEYS = %i[no_funding no_funding_early_years no_funding_subject].freeze

  def initialize(trainee, funding_eligibility: nil)
    @trainee = trainee
    @funding_eligibility = funding_eligibility || trainee.funding_eligibility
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
    eligible_for_funding? && (can_apply_for_bursary? || can_apply_for_scholarship? || can_apply_for_grant?)
  end

  def can_apply_for_bursary?
    eligible_for_funding? && (can_apply_for_tiered_bursary? || available_bursary_amount.present?)
  end

  def can_apply_for_tiered_bursary?
    eligible_for_funding? && trainee.early_years_postgrad?
  end

  def can_apply_for_scholarship?
    eligible_for_funding? && scholarship_amount.present?
  end

  def can_apply_for_grant?
    eligible_for_funding? && grant_amount.present?
  end

  def eligible_for_funding?
    return true unless FeatureService.enabled?(:funding_eligibility_step)

    # Treat nil and "eligible" the same. Only an explicit "not_eligible" answer
    # triggers the fund code exception check. Preserves prior behaviour for
    # legacy and in-flight trainees who haven't answered the question yet.
    return true if funding_eligibility != FUNDING_ELIGIBILITIES[:not_eligible]

    FundCodeException.applies_to?(allocation_subject:, academic_cycle:)
  end

  def eligibility_content_key
    return :training_bursary if trainee.early_years_postgrad?
    return :training_grant if trainee.early_years_salaried?
    return :no_funding if NON_EARLY_YEARS_NO_FUNDING_ROUTES.include?(training_route)
    return :no_funding_early_years if EARLY_YEARS_NO_FUNDING_ROUTES.include?(training_route)
    return teacher_degree_apprenticeship_content_key if training_route == TRAINING_ROUTE_ENUMS[:teacher_degree_apprenticeship]
    return :no_funding_subject if allocation_subject && funding_loaded? && !funding_for_subject?

    GRANT_ROUTES.include?(training_route) ? :grant : :bursary_scholarship
  end

  def no_funding?
    NO_FUNDING_CONTENT_KEYS.include?(eligibility_content_key)
  end

  def offer_exception_subject?
    FundCodeException.applies_to?(allocation_subject:, academic_cycle:)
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

private

  attr_reader :trainee, :funding_eligibility, :academic_cycle, :allocation_subject

  delegate :training_route, :course_subject_one, :bursary_tier, to: :trainee

  def available_bursary_amount
    available_amount(:bursary)
  end

  def funding_for_subject?
    available_amount(:bursary).present? || available_amount(:scholarship).present? || available_amount(:grant).present?
  end

  def teacher_degree_apprenticeship_content_key
    return :grant if funding_for_subject?
    return :no_funding unless allocation_subject
    return :grant unless funding_loaded?

    :no_funding_subject
  end

  def funding_loaded?
    return @funding_loaded if defined?(@funding_loaded)

    @funding_loaded = academic_cycle.present? && academic_cycle.funding_methods.exists?
  end

  def available_amount(funding_type)
    return unless allocation_subject && academic_cycle

    @available_amounts ||= {}
    return @available_amounts[funding_type] if @available_amounts.key?(funding_type)

    @available_amounts[funding_type] = allocation_subject.funding_methods.find_by(
      training_route:,
      funding_type:,
      academic_cycle:,
    )&.amount
  end
end

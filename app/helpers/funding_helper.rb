# frozen_string_literal: true

module FundingHelper
  def training_initiative_options(trainee)
    Funding::AvailableTrainingInitiativesService.call(academic_cycle: trainee.start_academic_cycle).sort
  end

  def funding_options(trainee)
    can_start_funding_section?(trainee) ? :funding_active : :funding_inactive
  end

  # Soft recheck reasons still outstanding (degree / employing school), or nil.
  def funding_recheck_changes(trainee)
    changes = trainee.progress.funding_recheck_changes
    return if changes.empty? || trainee.progress.funding

    changes
  end

  # Hard-reset reason until funding answers are entered again, or nil.
  def funding_removed_reason(trainee)
    return if trainee.progress.funding
    return if [
      trainee.training_initiative,
      trainee.applying_for_bursary,
      trainee.applying_for_scholarship,
      trainee.applying_for_grant,
    ].any? { |choice| !choice.nil? }

    trainee.progress.funding_removed_reason
  end

  def format_currency(amount)
    number_to_currency(
      amount,
      unit: "£",
      locale: :en,
      strip_insignificant_zeros: true,
    )
  end

  def funding_csv_export_path(funding_type)
    return polymorphic_path([:funding, funding_type], format: :csv) unless current_user.system_admin?

    polymorphic_path([:provider, :funding, funding_type], format: :csv)
  end

private

  def can_start_funding_section?(trainee)
    trainee.progress.course_details && trainee.start_academic_cycle.present?
  end
end

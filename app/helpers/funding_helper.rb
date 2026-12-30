# frozen_string_literal: true

module FundingHelper
  def training_initiative_options(trainee)
    Funding::AvailableTrainingInitiativesService.call(academic_cycle: trainee.start_academic_cycle).sort
  end

  # :funding_inactive until course details are done, :funding_blocked while the
  # degree / employing school the funding depends on isn't ready (drafts only).
  def funding_options(trainee)
    return :funding_inactive unless can_start_funding_section?(trainee)
    return :funding_blocked if trainee.draft? && funding_prerequisites(trainee).any?

    :funding_active
  end

  def can_start_funding_section?(trainee)
    trainee.progress.course_details && trainee.start_academic_cycle.present?
  end

  # :degree and/or :employing_school still to complete before Funding can start.
  def funding_prerequisites(trainee)
    FundingManager.new(trainee).funding_prerequisites
  end

  # Hint under the locked Funding row: the first outstanding prerequisite.
  def funding_prerequisite_hint(trainee)
    prerequisite = funding_prerequisites(trainee).first
    return if prerequisite.blank?

    I18n.t("views.forms.funding.prerequisites.#{prerequisite}.task")
  end

  # Soft recheck reasons still outstanding (employing school), or nil.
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

  def funding_prerequisite_path(trainee, detail)
    case detail.to_sym
    when :degree
      path_for_degrees(trainee)
    when :employing_school
      if trainee.requires_assessment_only_employing_school?
        edit_trainee_employing_schools_path(trainee)
      else
        edit_trainee_employing_schools_details_path(trainee)
      end
    end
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
end

# frozen_string_literal: true

module CourseFormHelpers
  def clear_funding_information(reason: nil)
    trainee.progress.funding = false
    trainee.progress.funding_recheck_employing_school = false
    trainee.progress.funding_removed_reason = reason

    trainee.assign_attributes(
      applying_for_bursary: nil,
      applying_for_scholarship: nil,
      applying_for_grant: nil,
      bursary_tier: nil,
    )
  end

  def clear_funding_information_if_needed
    return unless clear_funding_information?

    clear_funding_information(reason: funding_removed_reason_for_change)
    trainee.training_initiative = nil
  end

  def clear_funding_information?
    trainee.course_allocation_subject_id_changed? ||
      trainee.training_route_changed? ||
      start_academic_cycle_changing?
  end

  def course_allocation_subject
    SubjectSpecialism.find_by(name: course_subject_one)&.allocation_subject
  end

  def clear_all_course_related_stashes
    [
      IttDatesForm,
      StudyModesForm,
      SubjectSpecialismForm,
      LanguageSpecialismsForm,
      CourseEducationPhaseForm,
      CourseDetailsForm,
      PublishCourseDetailsForm,
    ].each do |klass|
      klass.new(trainee).clear_stash
    end

    clear_stash
  end

private

  def funding_removed_reason_for_change
    # First-time course details aren't a change, and there's nothing to re-enter
    # until funding has been started. Keep an earlier reason if funding was
    # already cleared and hasn't been entered again.
    return trainee.progress.funding_removed_reason unless funding_information_entered?

    if trainee.training_route_changed?
      "route"
    elsif trainee.course_allocation_subject_id_changed?
      "subject"
    elsif start_academic_cycle_changing?
      "academic_year"
    end
  end

  def funding_information_entered?
    trainee.progress.funding || [
      trainee.training_initiative,
      trainee.applying_for_bursary,
      trainee.applying_for_scholarship,
      trainee.applying_for_grant,
    ].any? { |choice| !choice.nil? }
  end

  # Compare the cycle the new start date would map to with the trainee's current cycle.
  # Prefer trainee_start_date when present (same rule as Trainees::SetAcademicCycles).
  def start_academic_cycle_changing?
    date = trainee.trainee_start_date.presence || trainee.itt_start_date
    return false if date.blank?
    return false unless trainee.trainee_start_date_changed? || trainee.itt_start_date_changed?

    AcademicCycle.for_date(date) != trainee.start_academic_cycle
  end
end

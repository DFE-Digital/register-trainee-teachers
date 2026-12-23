# frozen_string_literal: true

class RouteDataManager
  def initialize(trainee:)
    @trainee = trainee
  end

  def update_training_route!(route)
    trainee.training_route = route
    reset_trainee_details if trainee.training_route_changed?
    trainee.set_early_years_course_details
  end

private

  attr_reader :trainee

  def reset_trainee_details
    # Capture this before reset_trainee clears the funding answers.
    @funding_removed_reason = funding_removed_reason_after_route_change

    reset_trainee

    # Only reset progress for draft trainees. DO NOT reset progress for submitted trainees.
    reset_progress if trainee.draft?
  end

  def reset_trainee
    trainee.assign_attributes(trainee_attributes)
  end

  def reset_progress
    trainee.progress.assign_attributes(progress_attributes)
  end

  def trainee_attributes
    {}.merge(**course_details, **funding_details, **placement_detail)
  end

  def course_details
    {
      course_uuid: nil,
      course_education_phase: nil,
      course_subject_one: nil,
      course_subject_two: nil,
      course_subject_three: nil,
      course_age_range: nil,
      itt_start_date: nil,
      itt_end_date: nil,
      study_mode: nil,
    }
  end

  def funding_details
    {
      training_initiative: nil,
      applying_for_bursary: nil,
      applying_for_scholarship: nil,
      applying_for_grant: nil,
      bursary_tier: nil,
    }
  end

  def placement_detail
    {
      placement_detail: nil,
      placements: [],
    }
  end

  def progress_attributes
    {
      course_details: false,
      funding: false,
      placements: false,
      funding_recheck_employing_school: false,
      funding_removed_reason: @funding_removed_reason,
    }
  end

  def funding_removed_reason_after_route_change
    return "route" if funding_information_entered?

    trainee.progress.funding_removed_reason
  end

  def funding_information_entered?
    trainee.progress.funding || [
      trainee.training_initiative,
      trainee.applying_for_bursary,
      trainee.applying_for_scholarship,
      trainee.applying_for_grant,
    ].any? { |choice| !choice.nil? }
  end
end

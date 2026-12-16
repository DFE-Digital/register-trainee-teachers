# frozen_string_literal: true

module CourseDetails
  class View < ApplicationComponent
    include SummaryHelper
    include CourseDetailsHelper
    include TraineeHelper

    def initialize(data_model:, has_errors: false, editable: false, header_level: 3)
      @data_model = data_model
      @trainee = data_model.is_a?(Trainee) ? data_model : data_model.trainee
      @has_errors = has_errors
      @editable = editable
      @header_level = header_level
    end

    def summary_title
      t("components.course_detail.title")
    end

    def rows
      [
        route_and_course_details_row,
        education_phase_row,
        subject_row,
        age_range_row,
        study_mode_row,
        course_date_row(itt_start_date, :start),
        course_date_row(itt_end_date, :end),
        cohort_row,
        course_length_row,
      ].compact
    end

  private

    attr_accessor :data_model, :trainee, :has_errors, :editable, :header_level

    def route_and_course_details_row
      {
        field_label: t("components.course_detail.course_and_route"),
        field_value: tag.div(
          t("activerecord.attributes.trainee.training_routes.#{data_model.training_route}"),
          class: "govuk-!-margin-bottom-2",
        ) + (course_details.present? ? tag.span(course_details, class: "govuk-hint") : "".html_safe),
        action_url: edit_trainee_training_route_path(trainee, context: "edit-course"),
      }
    end

    def education_phase_row
      if non_early_year_route?
        {
          field_value: data_model.course_education_phase&.upcase_first,
          field_label: t("components.course_detail.education_phase"),
          action_url: edit_trainee_course_education_phase_path(trainee),
        }
      end
    end

    def subject_row
      if non_early_year_route?
        default_mappable_field(subject_names, t("components.course_detail.subject"))
      end
    end

    def age_range_row
      if non_early_year_route?
        default_mappable_field(course_age_range, t("components.course_detail.age_range"))
      end
    end

    def study_mode_row
      # The EYTDA is full time only, so there's nothing to change.
      if RouteTerminology.eytda?(data_model)
        {
          field_value: RouteTerminology.t(data_model, "components.course_detail.study_mode_values.full_time"),
          field_label: RouteTerminology.t(data_model, "components.course_detail.study_mode"),
          action_url: nil,
        }
      elsif requires_study_mode?
        default_mappable_field(study_mode, t("components.course_detail.study_mode"))
      end
    end

    def requires_study_mode?
      [
        TRAINING_ROUTE_ENUMS[:assessment_only],
        TRAINING_ROUTE_ENUMS[:early_years_assessment_only],
      ].exclude?(data_model.training_route)
    end

    def course_date_row(value, context)
      default_mappable_field(value, RouteTerminology.t(data_model, "components.course_detail.itt_#{context}_date").html_safe)
    end

    # EYTDA: the cohort, once there's a start date. It's missing until it's answered,
    # unless the course starts before Cohort 1 or the record can't be changed any more.
    def cohort_row
      return unless trainee.requires_level_five_declaration? && data_model.itt_start_date.is_a?(Date)

      offered = EytdaCohorts.offered(start_date: data_model.itt_start_date, year_two_entry: trainee.level_five_qualification == true)
      label = t("components.course_detail.cohort")
      not_provided = t("components.course_detail.cohort_not_provided")
      return { field_value: not_provided, field_label: label, action_url: nil } if offered.none?

      if offered.include?(data_model.cohort_number)
        default_mappable_field(cohort_text(data_model.cohort_number), label)
      else
        default_mappable_field(cohort_missing? ? nil : not_provided, label)
      end
    end

    def cohort_missing?
      trainee.awaiting_action? && !EytdaCohorts.before_first?(data_model.itt_start_date)
    end

    def cohort_text(number)
      tag.div(t("components.course_detail.cohort_name", number:)) +
        tag.span(t("components.course_detail.cohort_year", year: EytdaCohorts.academic_year(number)), class: "govuk-hint")
    end

    # EYTDA: a course the provider confirmed is longer than the usual 21 or 33 months.
    def course_length_row
      return unless extended_course_confirmed? && trainee.level_five_course_months

      start_date = data_model.itt_start_date
      end_date = data_model.itt_end_date
      return unless start_date.is_a?(Date) && end_date.is_a?(Date)

      key = trainee.level_five_qualification ? :level_five : :no_level_five
      length = TrainingRouteManager.course_length_text(trainee.level_five_course_months)
      value = tag.div(course_length_text(start_date, end_date)) +
        tag.span(t("components.course_detail.course_length_confirmed.#{key}", length:), class: "govuk-hint")
      default_mappable_field(value, t("components.course_detail.course_length"))
    end

    def extended_course_confirmed?
      data_model.is_a?(CourseDetailsForm) ? data_model.extended_course_confirmed? : trainee.extended_course_confirmed
    end

    def non_early_year_route?
      EARLY_YEARS_TRAINING_ROUTES.exclude?(data_model.training_route)
    end

    def manual_entry_primary_phase?
      data_model.is_a?(CourseDetailsForm) && data_model.course_education_phase == COURSE_EDUCATION_PHASE_ENUMS[:primary]
    end

    def course_details
      return "#{course.name} (#{course.code})" if course
      # The route names the apprenticeship, so the shared "Early years ITT" subject isn't shown.
      return if RouteTerminology.eytda?(data_model)

      return primary_allocation_subject if manual_entry_primary_phase? && non_early_year_route?

      data_model.course_allocation_subject&.name
    end

    def primary_allocation_subject
      SubjectSpecialism.find_by(name: primary_course_subject).allocation_subject.name
    end

    def primary_course_subject
      if data_model.primary_course_subjects&.to_sym == :other
        CourseSubjects::PRIMARY_TEACHING
      else
        PUBLISH_PRIMARY_SUBJECT_SPECIALISM_MAPPING[data_model.primary_course_subjects].first
      end
    end

    def subject_names
      if manual_entry_primary_phase? && data_model.primary_course_subjects&.to_sym != :other
        return data_model.primary_course_subjects
      end

      if data_model.course_subject_one.present?
        subjects_for_summary_view(
          *[
            data_model.course_subject_one,
            data_model.course_subject_two,
            data_model.course_subject_three,
          ].map { |s| format_language(s) },
        )
      end
    end

    def course_age_range
      if data_model.course_age_range.present?
        age_range_for_summary_view(data_model.course_age_range)
      end
    end

    def study_mode
      t("components.course_detail.study_mode_values.#{data_model.study_mode}") if data_model.study_mode.present?
    end

    def itt_start_date
      if data_model.itt_start_date.present?
        date_for_summary_view(data_model.itt_start_date)
      end
    end

    def itt_end_date
      return t("components.confirmation.not_provided_from_hesa_update") if data_model.itt_end_date.blank? && trainee.hesa_record?

      if data_model.itt_end_date.present?
        date_for_summary_view(data_model.itt_end_date)
      end
    end

    def course
      @course ||= trainee.available_courses(data_model.training_route)&.find_by(uuid: data_model.course_uuid)
    end

    def default_mappable_field(field_value, field_label)
      { field_value: field_value, field_label: field_label, action_url: edit_trainee_course_details_path(trainee) }
    end
  end
end

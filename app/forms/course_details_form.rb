# frozen_string_literal: true

class CourseDetailsForm < TraineeForm
  include CourseFormHelpers
  include DatesHelper
  include HesaCourseAgeRangeSync
  include HesaCourseStudyModeSync

  FIELDS = %i[
    course_uuid
    course_subject_one
    course_subject_one_raw
    course_subject_two
    course_subject_two_raw
    course_subject_three
    course_subject_three_raw
    course_allocation_subject
    start_day
    start_month
    start_year
    end_day
    end_month
    end_year
    main_age_range
    additional_age_range
    study_mode
    primary_course_subjects
    training_route
    extended_course_confirmed
    course_length_warning_shown
    cohort_number
    cohort_question_shown
  ].freeze

  COURSE_DATES = %i[
    start_day
    start_month
    start_year
    end_day
    end_month
    end_year
  ].freeze

  attr_accessor(*FIELDS)

  before_validation :sanitise_course_dates
  before_validation :sanitise_subjects

  validates :course_subject_one, autocomplete: true, presence: true, if: :requires_secondary_subjects?
  validate :primary_courses_valid, if: :requires_primary_subjects?

  validate :course_subject_two_valid, if: :require_subject?
  validates :course_subject_two, autocomplete: true, if: :require_subject?

  validate :course_subject_three_valid, if: :require_subject?
  validates :course_subject_three, autocomplete: true, if: :require_subject?

  validate :age_range_valid, if: :require_age_range?
  validates :additional_age_range, presence: true, if: -> { other_age_range? && require_age_range? }

  validates :study_mode, inclusion: { in: TRAINEE_STUDY_MODE_ENUMS.keys }, if: :requires_study_mode?

  validate :itt_start_date_valid
  validate :itt_end_date_valid
  validate :extended_course_confirmed_valid
  validate :cohort_number_valid

  delegate :apply_application?, :requires_study_mode?, to: :trainee
  delegate :training_route, to: :training_routes_form

  MAX_END_YEARS = 4

  def initialize(...)
    super
    @primary_course_subjects ||= set_primary_phase_subjects if primary_phase?
    @training_routes_form = TrainingRoutesForm.new(trainee)
    @course_allocation_subject ||= set_early_years_attributes if early_years_route?
  end

  def early_years_route?
    EARLY_YEARS_TRAINING_ROUTES.include?(training_route)
  end

  def course_age_range
    return unless require_age_range?

    (other_age_range? ? additional_age_range : main_age_range).split(" to ")
  end

  def itt_start_date
    new_date({ year: start_year, month: start_month, day: start_day })
  end

  def itt_end_date
    return if end_date_not_required? && end_date_not_provided?

    new_date({ year: end_year, month: end_month, day: end_day })
  end

  # Early years teacher degree apprenticeship: the usual course length in
  # months. 21 for Year 2 entry, otherwise (including before the Level 5
  # declaration) 33. Nil on other routes.
  delegate :level_five_course_months, to: :trainee

  # "21 months" or "33 months".
  def usual_course_length_text
    TrainingRouteManager.course_length_text(level_five_course_months) if level_five_course_months
  end

  # The end date the usual course length gives: the start date plus the course length.
  # Only used to tell when a course is longer than usual; it isn't filled in.
  def level_five_end_date
    start = itt_start_date
    start + level_five_course_months.months if level_five_course_months && start.is_a?(Date)
  end

  # Once the Level 5 declaration is answered, the course runs past the usual
  # length it sets. Any later end date is allowed, with no latest year, but the
  # provider confirms a longer course.
  def course_longer_than_usual?
    return false unless course_length_section? && level_five_end_date && itt_end_date.is_a?(Date)

    itt_end_date > level_five_end_date
  end

  # The checkbox sends "1" or "0".
  def extended_course_confirmed?
    ActiveModel::Type::Boolean.new.cast(extended_course_confirmed) == true
  end

  # The Course length section is on the page for an EYTDA trainee with the Level 5
  # question answered. It shows when the course is longer than usual.
  def course_length_section?
    trainee.requires_level_five_declaration? && !trainee.level_five_qualification.nil?
  end

  # The page sends this once the provider has seen the Course length warning.
  def course_length_warning_shown?
    ActiveModel::Type::Boolean.new.cast(course_length_warning_shown) == true
  end

  # The first time a longer course comes up, warn rather than show an error.
  def warn_about_course_length
    errors.delete(:extended_course_confirmed) unless course_length_warning_shown?
  end

  # The radios send "1", "2" and so on.
  def cohort_number=(value)
    @cohort_number = value.presence&.to_i
  end

  # The course starts before Cohort 1, so the provider can leave the cohort blank.
  def starts_before_cohorts?
    trainee.requires_level_five_declaration? && itt_start_date.is_a?(Date) && EytdaCohorts.before_first?(itt_start_date)
  end

  # The provider has carried on without a cohort, and can provide it later.
  def cohort_not_provided?
    cohort_question? && selected_cohort.nil? && starts_before_cohorts?
  end

  # EYTDA: the cohorts for the course start date and the Level 5 declaration.
  def offered_cohorts
    offered_cohorts_for(itt_start_date)
  end

  # The cohort chosen, while it's still offered.
  def selected_cohort
    cohort_number if offered_cohorts.include?(cohort_number)
  end

  # Every cohort the page could need: the page script shows the ones offered as the dates change.
  def listed_cohorts
    (1..EytdaCohorts.number_for(EytdaCohorts.last_start_date)).to_a
  end

  # The question needs both dates, so it isn't asked while the provider is still entering them.
  def cohort_question?
    offered_cohorts.any? && itt_end_date.is_a?(Date) && itt_start_date < itt_end_date
  end

  # The cohort the provider chose, now or before. Not one selected for them.
  def previous_cohort
    (cohort_number unless @cohort_preselected) || trainee.cohort_number
  end

  # Why the cohort has to be chosen again. Nil when it doesn't.
  def cohort_changed_reason
    return if starts_before_cohorts?
    return if previous_cohort.nil? || offered_cohorts.include?(previous_cohort)

    # The dates are saved with the cohort, so if it doesn't fit the saved start date the Level 5 declaration changed.
    level_five_changed = trainee.cohort_number.present? && offered_cohorts_for(trainee.itt_start_date).exclude?(trainee.cohort_number)
    level_five_changed ? :level_five_changed : :dates_changed
  end

  # Needs an answer, before and after the trainee is registered, unless the course starts before Cohort 1.
  def cohort_required?
    offered_cohorts.any? && !starts_before_cohorts?
  end

  # When there's only one cohort, select it for the provider to check. Not when
  # they had chosen another, so they don't miss the change.
  def preselect_cohort
    return unless preselect_cohort? && !cohort_question_shown? && offered_cohorts.one? && !starts_before_cohorts?

    @cohort_preselected = true
    self.cohort_number = offered_cohorts.first
    fields[:cohort_number] = cohort_number
  end

  def preselect_cohort?
    trainee.draft? && previous_cohort.nil?
  end

  # The page sends this once the provider has seen the cohort question.
  def cohort_question_shown?
    ActiveModel::Type::Boolean.new.cast(cohort_question_shown) == true
  end

  # The first time the question comes up, ask it rather than show an error.
  def ask_for_cohort
    errors.delete(:cohort_number) unless cohort_question_shown?
  end

  # A cohort that's no longer offered is missing too, though there's one saved.
  def missing_fields
    fields = super
    errors.include?(:cohort_number) ? [fields.flatten | [:cohort_number]] : fields
  end

  def save!
    if valid?
      update_trainee_attributes
      sync_hesa_course_age_range
      sync_hesa_course_study_mode
      clear_funding_information if clear_funding_information?
      Trainees::Update.call(trainee:)
      clear_all_course_related_stashes
    else
      false
    end
  end

  def additional_subjects?
    course_subject_two.present? || course_subject_three.present?
  end

  def require_subject?
    EARLY_YEARS_TRAINING_ROUTES.exclude?(training_route)
  end

  def require_age_range?
    EARLY_YEARS_TRAINING_ROUTES.exclude?(training_route)
  end

  def course_education_phase
    @course_education_phase ||= ::CourseEducationPhaseForm.new(trainee).course_education_phase
  end

  def course_allocation_subject
    @course_allocation_subject ||= SubjectSpecialism.find_by(name: course_subject_one)&.allocation_subject
  end

  def primary_phase?
    course_education_phase == COURSE_EDUCATION_PHASE_ENUMS[:primary]
  end

  def attrs_from_course_age_range(course_age_range)
    age_range = DfE::ReferenceData::AgeRanges::AGE_RANGES.one(course_age_range)

    attrs = {}
    if age_range.present? && !trainee.early_years_route?
      attrs[:"#{age_range[:option]}_age_range"] = course_age_range.join(" to ")
      attrs[:main_age_range] = :other if age_range[:option] == :additional
    end

    attrs
  end

  def nullify_and_stash!
    opts = FIELDS.index_with { nil }
    assign_attributes_and_stash(opts)
  end

private

  attr_reader :training_routes_form

  def requires_secondary_subjects?
    !primary_phase? && require_subject?
  end

  def requires_primary_subjects?
    primary_phase? && require_subject?
  end

  def compute_fields
    compute_attributes_from_trainee.merge(new_attributes)
  end

  def other_age_range?
    main_age_range&.to_sym == :other
  end

  def primary_with_other?
    primary_course_subjects&.to_sym == :other
  end

  def set_primary_phase_subjects
    return if course_subject_one.blank?

    PUBLISH_PRIMARY_SUBJECT_SPECIALISM_MAPPING.key([course_subject_one, course_subject_two, course_subject_three].compact_blank) || :other
  end

  def set_course_subject_from_primary_phase
    if PUBLISH_PRIMARY_SUBJECTS.include?(primary_course_subjects)
      @course_subject_one, @course_subject_two, @course_subject_three = PUBLISH_PRIMARY_SUBJECT_SPECIALISM_MAPPING[primary_course_subjects]
    end

    @course_subject_one = ::CourseSubjects::PRIMARY_TEACHING if primary_with_other?
  end

  def set_early_years_attributes
    @course_subject_one = ::CourseSubjects::EARLY_YEARS_TEACHING

    @course_allocation_subject = SubjectSpecialism.find_by(name: @course_subject_one)&.allocation_subject
  end

  def update_trainee_attributes
    attributes = {
      course_uuid:,
      itt_start_date:,
      itt_end_date:,
      training_route:,
      course_education_phase:,
    }

    set_course_subject_from_primary_phase if primary_phase?

    attributes.merge!(course_uuid: nil) if course_allocation_subject_changed?

    if early_years_route?
      attributes.merge!({
        course_subject_one: course_subject_one,
        course_subject_two: nil,
        course_subject_three: nil,
        course_age_range: nil,
        course_allocation_subject: course_allocation_subject,
      })
    else
      attributes.merge!({
        course_subject_one: course_subject_one,
        course_subject_two: course_subject_two.presence,
        course_subject_three: course_subject_three.presence,
        course_age_range: course_age_range,
        course_allocation_subject: course_allocation_subject,
      })
    end

    if requires_study_mode?
      attributes.merge!({
        study_mode:,
      })
    end

    # Kept only while the course is longer than usual.
    attributes[:extended_course_confirmed] = course_longer_than_usual? && extended_course_confirmed?
    attributes[:cohort_number] = selected_cohort if trainee.requires_level_five_declaration?

    trainee.assign_attributes(attributes)
  end

  def compute_attributes_from_trainee
    attributes = {
      course_uuid: trainee.course_uuid,
      start_day: trainee.itt_start_date&.day,
      start_month: trainee.itt_start_date&.month,
      start_year: trainee.itt_start_date&.year,
      end_day: trainee.itt_end_date&.day,
      end_month: trainee.itt_end_date&.month,
      end_year: trainee.itt_end_date&.year,
      extended_course_confirmed: trainee.extended_course_confirmed,
      cohort_number: trainee.cohort_number,
    }

    unless trainee.early_years_route?
      attributes.merge!({
        course_subject_one: trainee.course_subject_one,
        course_subject_two: trainee.course_subject_two,
        course_subject_three: trainee.course_subject_three,
      })
    end

    if trainee.requires_study_mode?
      attributes.merge!({
        study_mode: trainee.study_mode,
      })
    end

    age_range = DfE::ReferenceData::AgeRanges::AGE_RANGES.one(trainee.course_age_range)

    if age_range.present? && !trainee.early_years_route?
      attributes[:"#{age_range[:option]}_age_range"] = trainee.course_age_range.join(" to ")
      attributes[:main_age_range] = :other if age_range[:option] == :additional
    end

    attributes
  end

  def new_date(date_hash)
    date_args = date_hash.values.map(&:to_i)
    valid_date?(date_args) ? Date.new(*date_args) : InvalidDate.new(date_hash)
  end

  def primary_courses_valid
    if primary_course_subjects.blank?
      errors.add(:primary_course_subjects, :blank)
    end

    if primary_with_other?
      errors.add(:course_subject_two, :blank) if course_subject_two.blank?
    elsif PUBLISH_PRIMARY_SUBJECTS.exclude?(primary_course_subjects)
      errors.add(:primary_course_subjects, :inclusion)
    end
  end

  def age_range_valid
    if main_age_range.blank?
      errors.add(:main_age_range, :blank)
    elsif other_age_range? && additional_age_range.blank?
      errors.add(:additional_age_range, :blank)
    end
  end

  def itt_start_date_valid
    if [start_day, start_month, start_year].all?(&:blank?)
      errors.add(:itt_start_date, date_error(:blank))
    elsif start_year.to_i > next_year
      errors.add(:itt_start_date, date_error(:future))
    elsif !itt_start_date.is_a?(Date)
      errors.add(:itt_start_date, date_error(:invalid))
    elsif before_academic_cycle_starts?(itt_start_date)
      errors.add(:itt_start_date, date_error(:too_old))
    end
  end

  def itt_end_date_valid
    return true if end_date_not_required? && end_date_not_provided?

    if [end_day, end_month, end_year].all?(&:blank?)
      errors.add(:itt_end_date, date_error(:blank))
    elsif (eytda_error = eytda_end_date_error)
      errors.add(:itt_end_date, eytda_error)
    elsif end_year.to_i > latest_end_year && !course_length_section?
      errors.add(:itt_end_date, date_error(:future), year: latest_end_year)
    elsif !itt_end_date.is_a?(Date) || (course_length_section? && !end_year.to_s.strip.match?(/\A\d{4}\z/))
      errors.add(:itt_end_date, date_error(:invalid))
    elsif itt_end_date < 10.years.ago
      errors.add(:itt_end_date, date_error(:too_old))
    end

    additional_validation = !errors.attribute_names.intersect?(%i[itt_start_date itt_end_date])

    if additional_validation && itt_start_date >= itt_end_date
      errors.add(:itt_end_date, date_error(:before_or_same_as_start_date))
    end
  end

  # EYTDA: say what to correct in the expected end date, rather than "Enter a valid
  # expected end date" for every problem. Nil when the date is whole and real.
  def eytda_end_date_error
    return unless trainee.requires_level_five_declaration?
    return :eytda_incomplete if [end_day, end_month, end_year].any?(&:blank?)
    return :eytda_year_format unless end_year.to_s.strip.match?(/\A\d{4}\z/)

    :eytda_not_real unless itt_end_date.is_a?(Date)
  end

  # The EYTDA error says "course start date" rather than "ITT start date".
  def date_error(type)
    RouteTerminology.error_type(trainee, type)
  end

  # The latest year an expected end date can be in. An EYTDA course with the
  # Level 5 question answered has no latest year.
  def latest_end_year
    next_year + MAX_END_YEARS
  end

  def fields_to_ignore_before_stash
    %i[course_length_warning_shown cohort_question_shown]
  end

  # A course longer than the usual 21 or 33 months needs the provider to confirm it.
  def extended_course_confirmed_valid
    return if errors.include?(:itt_start_date) || errors.include?(:itt_end_date)
    return unless course_longer_than_usual? && !extended_course_confirmed?

    errors.add(:extended_course_confirmed, :blank, length: usual_course_length_text)
  end

  def cohort_number_valid
    return if errors.include?(:itt_start_date) || errors.include?(:itt_end_date)
    return if selected_cohort || !cohort_required?

    errors.add(:cohort_number, cohort_changed_reason || :blank)
  end

  def offered_cohorts_for(start_date)
    return [] unless trainee.requires_level_five_declaration?

    EytdaCohorts.offered(start_date: start_date, year_two_entry: trainee.level_five_qualification == true)
  end

  def course_subject_two_valid
    return if course_subject_two.blank?

    errors.add(:course_subject_two, :duplicate) if course_subject_one == course_subject_two
  end

  def course_subject_three_valid
    return if course_subject_three.blank?

    errors.add(:course_subject_three, :duplicate) if [course_subject_one, course_subject_two].include?(course_subject_three)
  end

  def next_year
    Time.zone.now.year.next
  end

  def before_academic_cycle_starts?(date)
    return false unless date && academic_cycle

    date < academic_cycle.start_date
  end

  def course
    @course ||= trainee.available_courses&.find_by(uuid: course_uuid)
  end

  def academic_cycle
    @academic_cycle ||= (AcademicCycle.for_year(course.recruitment_cycle_year) if course)
  end

  def sanitise_subjects
    return if course_subject_two.present? || course_subject_two_raw.present?

    self.course_subject_two = course_subject_three
    self.course_subject_two_raw = course_subject_three_raw

    self.course_subject_three = nil
    self.course_subject_three_raw = nil
  end

  def sanitise_course_dates
    return if COURSE_DATES.any?(&:nil?)

    COURSE_DATES.each do |date_attribute|
      sanitised_date = public_send(date_attribute).to_s.gsub(/\s+/, "")
      public_send("#{date_attribute}=", sanitised_date)
    end
  end

  def course_allocation_subject_changed?
    trainee.course_allocation_subject != course_allocation_subject
  end
end

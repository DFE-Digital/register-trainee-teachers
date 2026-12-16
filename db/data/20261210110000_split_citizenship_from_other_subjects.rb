# frozen_string_literal: true

# Citizenship gets its own funding subject again, so funding (for example a
# bursary) can be set for Citizenship on its own instead of for every subject in
# Other subjects. Reuses the Citizenship funding subject marked as no longer
# used in 2022 (AddDeprecatedAllocationSubjects), keeping its DTTP id.
#
# Citizenship trainees starting in 2027 to 2028 or later move to it. Earlier
# years stay under Other subjects.
class SplitCitizenshipFromOtherSubjects < ActiveRecord::Migration[8.1]
  FIRST_START_YEAR = 2027

  def up
    citizenship = AllocationSubject.find_or_initialize_by(name: AllocationSubjects::CITIZENSHIP)
    citizenship.update!(deprecated_on: nil)
    move_specialism_to(citizenship)
    move_trainees(from: other_subjects, to: citizenship)
  end

  def down
    citizenship = AllocationSubject.find_by!(name: AllocationSubjects::CITIZENSHIP)
    move_specialism_to(other_subjects)
    move_trainees(from: citizenship, to: other_subjects)
    citizenship.update!(deprecated_on: Time.zone.today)
  end

private

  def other_subjects = AllocationSubject.find_by!(name: AllocationSubjects::OTHER_SUBJECTS)

  def move_specialism_to(allocation_subject)
    specialism = SubjectSpecialism.find_or_initialize_by(name: CourseSubjects::CITIZENSHIP)
    specialism.allocation_subject = allocation_subject
    specialism.save!
  end

  # Draft trainees are saved normally, so their funding answers are cleared and
  # the provider is asked again (Trainees::RecheckAfterCourseChange). Registered
  # trainees only have the subject changed.
  def move_trainees(from:, to:)
    trainees = Trainee.where(course_subject_one: CourseSubjects::CITIZENSHIP, course_allocation_subject: from,
                             start_academic_cycle_id: cycle_ids)

    trainees.draft.find_each { |trainee| trainee.update!(course_allocation_subject: to) }
    trainees.where.not(state: :draft).update_all(course_allocation_subject_id: to.id, updated_at: Time.current)
  end

  def cycle_ids
    AcademicCycle.all.select { |cycle| cycle.start_year >= FIRST_START_YEAR }.map(&:id)
  end
end

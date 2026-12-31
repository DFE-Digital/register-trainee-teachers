# frozen_string_literal: true

class MoveCitizenshipToItsOwnAllocationSubject < ActiveRecord::Migration[8.1]
  def up
    citizenship = AllocationSubject.find_or_create_by!(name: AllocationSubjects::CITIZENSHIP)
    citizenship.update!(deprecated_on: nil)

    SubjectSpecialism.find_by!(name: CourseSubjects::CITIZENSHIP).update!(allocation_subject: citizenship)

    Trainee.where(course_subject_one: CourseSubjects::CITIZENSHIP)
           .update_all(course_allocation_subject_id: citizenship.id)
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end

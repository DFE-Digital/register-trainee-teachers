# frozen_string_literal: true

class AddCohortNumberToTrainees < ActiveRecord::Migration[8.1]
  def change
    # Early years teacher degree apprenticeship (EYTDA): the cohort the trainee is
    # joining. Cohort 1 is the 2026 to 2027 academic year (EytdaCohorts).
    add_column :trainees, :cohort_number, :integer
  end
end

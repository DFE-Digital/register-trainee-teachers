# frozen_string_literal: true

class AddStudentFinanceAndQualificationsToFundingMethods < ActiveRecord::Migration[8.1]
  def change
    # Whether trainees must qualify for student finance to get this bursary or
    # scholarship. Nil when the question isn't asked (grants, Early years tiered
    # bursary, and records added before the question existed).
    add_column :funding_methods, :student_finance_required, :boolean # rubocop:disable Rails/ThreeStateBooleanColumn
    # The qualifications that make trainees eligible for a postgraduate bursary
    # or scholarship. Empty when the question isn't asked.
    add_column :funding_methods, :eligible_qualifications, :string, array: true, default: [], null: false
  end
end

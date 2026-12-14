# frozen_string_literal: true

class RemoveNiNumberFromHesaTables < ActiveRecord::Migration[8.1]
  def change
    safety_assured do
      remove_column :hesa_trainee_details, :ni_number, :string
      remove_column :hesa_students, :ni_number, :string
    end
  end
end

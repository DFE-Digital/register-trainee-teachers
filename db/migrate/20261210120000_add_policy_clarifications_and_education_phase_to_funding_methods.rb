# frozen_string_literal: true

class AddPolicyClarificationsAndEducationPhaseToFundingMethods < ActiveRecord::Migration[8.1]
  def change
    # Questions waiting for policy to be confirmed, with what needs clarifying,
    # for example { "student_finance" => "Does this apply to self-funders?" }.
    add_column :funding_methods, :policy_clarifications, :jsonb, default: {}, null: false
    add_column :funding_methods, :education_phase, :integer
  end
end

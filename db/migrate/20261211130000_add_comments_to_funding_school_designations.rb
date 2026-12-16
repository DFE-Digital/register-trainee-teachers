# frozen_string_literal: true

class AddCommentsToFundingSchoolDesignations < ActiveRecord::Migration[8.1]
  def change
    # Notes from the CSV upload's check page and the file's own Comments.
    add_column :funding_school_designations, :comments, :text
  end
end

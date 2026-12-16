# frozen_string_literal: true

class AddLaNameAndRegionToSchools < ActiveRecord::Migration[8.1]
  def change
    # From Get Information about Schools: "LA (name)" and "GOR (name)". Shown
    # in Funding schools management and filled by the GIAS import and the
    # funding schools CSV upload.
    add_column :schools, :la_name, :string
    add_column :schools, :region, :string
  end
end

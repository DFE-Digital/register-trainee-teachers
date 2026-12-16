# frozen_string_literal: true

class SelectPlacementSchoolForm
  include ActiveModel::Model
  include ActiveModel::AttributeAssignment
  include ActiveModel::Validations::Callbacks

  attr_accessor :slug, :school_id, :query, :trainee

  validate :school_id_present

  def initialize(trainee:, query:, placement_slug: nil)
    @trainee = trainee
    @query = query
    @slug = placement_slug
  end

private

  # EYTDA trainees' placements are in settings, so the error says "setting".
  def school_id_present
    errors.add(:school_id, RouteTerminology.error_type(trainee, :blank)) if school_id.blank?
  end
end

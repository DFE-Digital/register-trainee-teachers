# frozen_string_literal: true

module Schools
  # Soft-recheck funding when an already-entered employing school changes and
  # funding depends on school designation (Funding::RecheckAfterChange).
  module RechecksFunding
    EMPLOYING_SCHOOL_ATTRIBUTES = %w[
      employing_school_id
      employing_school_not_applicable
      employing_school_name
      employing_school_urn
      employing_school_postcode
    ].freeze

    def save!
      return super unless valid?

      already_entered = trainee.employing_school_recorded?
      assign_attributes_to_trainee
      changed = already_entered && trainee.changed.intersect?(EMPLOYING_SCHOOL_ATTRIBUTES)

      super.tap do
        Funding::RecheckAfterChange.call(trainee: trainee, changed: :employing_school) if changed
      end
    end
  end
end

# frozen_string_literal: true

module Funding
  # When a draft trainee's degree changes whether it's relevant to the course
  # subject and the funding depends on that, the funding answers are cleared and
  # the section goes back to not started (Progress#funding_removed_reason: "degree").
  class ResetAfterDegreeChange
    include ServicePattern

    def initialize(trainee:)
      @trainee = trainee
    end

    def call
      return false unless trainee&.persisted?

      # Fresh copy so the caller's unsaved changes aren't mutated unexpectedly.
      @trainee = Trainee.find(trainee.id)
      return false unless trainee.draft?
      return false unless funding_started?
      return false unless FundingManager.new(trainee).funding_depends_on?(:degree)

      trainee.assign_attributes(
        training_initiative: nil,
        applying_for_bursary: nil,
        applying_for_scholarship: nil,
        applying_for_grant: nil,
        bursary_tier: nil,
      )
      trainee.progress.funding = false
      trainee.progress.funding_removed_reason = "degree"
      trainee.save!
      true
    end

  private

    attr_reader :trainee

    def funding_started?
      trainee.progress.funding ||
        ProgressService.call(validator: Funding::FormValidator.new(trainee), progress_value: false).started?
    end
  end
end

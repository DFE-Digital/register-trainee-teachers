# frozen_string_literal: true

module Funding
  # After a draft trainee's degree or employing school changes, the funding is
  # checked again when it depends on that detail: a completed funding section
  # goes back to in progress, and the draft / funding confirm pages say why
  # until the provider confirms it. Funding answers are kept.
  class RecheckAfterChange
    include ServicePattern

    CHANGES = %i[degree employing_school].freeze

    def initialize(trainee:, changed:)
      @trainee = trainee
      @changed = changed.to_sym
    end

    def call
      raise(ArgumentError, "unknown change: #{changed}") unless CHANGES.include?(changed)
      return false unless trainee&.persisted?

      # Fresh copy so the caller's unsaved changes aren't mutated unexpectedly.
      @trainee = Trainee.find(trainee.id)
      return false unless trainee.draft?
      return false unless funding_started?
      return false unless FundingManager.new(trainee).funding_depends_on?(changed)

      trainee.progress.funding = false
      trainee.progress.funding_removed_reason = nil
      trainee.progress.public_send("funding_recheck_#{changed}=", true)
      trainee.save!
      true
    end

  private

    attr_reader :trainee, :changed

    def funding_started?
      trainee.progress.funding ||
        ProgressService.call(validator: Funding::FormValidator.new(trainee), progress_value: false).started?
    end
  end
end

# frozen_string_literal: true

module Trainees
  class ReviewDraftsController < BaseController
    prepend_before_action :ensure_trainee_is_draft!

    def show
      page_tracker.save_as_origin!

      # The flash only says Funding was opened too early; what's still missing is
      # worked out now so the summary clears once the provider has added it.
      @funding_prerequisites = flash[:funding_prerequisites] ? FundingManager.new(trainee).funding_prerequisites : []
    end
  end
end

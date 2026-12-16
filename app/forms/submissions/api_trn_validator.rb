# frozen_string_literal: true

module Submissions
  class ApiTrnValidator < BaseValidator
    include FundingHelper

    def all_errors
      @all_errors ||= sections.each_with_object({}) do |section, errors_hash|
        next unless validator_keys.include?(section)

        validation = validator(section)
        next if validation.validate

        # The API has no cohort field, so the provider adds the cohort in Register.
        messages = validation.errors.messages.except(:cohort_number)
        errors_hash[section] = messages if messages.any?
      end
    end

    def errors_count
      @errors_count ||= all_errors.values.sum { |section| section.values.sum(&:length) }
    end

  private

    def sections
      [
        :contact_details, :diversity,
        *(:degrees if trainee.requires_degree?),
        :course_details, # `:training_details` seems unnecessary as it only details trainee_id which according to DD is not needed
        *(:placements if trainee.requires_placements?),
        *(:funding if trainee.requires_funding?),
        *(:iqts_country if trainee.requires_iqts_country?)
      ]
    end
  end
end

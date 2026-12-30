# frozen_string_literal: true

module Funding
  module Parsers
    class TrainingPartnerTraineeSummaries < Base
      class << self
        def id_column
          "Provider"
        end

        def required_headers
          %w[Provider Description]
        end

        def expected_headers
          [
            "Academic year",
            "Provider",
            "Provider name",
            "Subject",
            "Description",
            "Funding/trainee",
            "Trainees",
            "Total Funding",
          ]
        end
      end
    end
  end
end

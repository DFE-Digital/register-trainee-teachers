# frozen_string_literal: true

module SystemAdmin
  class FundingUploadForm
    include ActiveModel::Model

    PARSERS = {
      "training_partner_trainee_summary" => ::Funding::Parsers::TrainingPartnerTraineeSummaries,
      "training_partner_payment_schedule" => ::Funding::Parsers::TrainingPartnerPaymentSchedules,
      "provider_trainee_summary" => ::Funding::Parsers::ProviderTraineeSummaries,
      "provider_payment_schedule" => ::Funding::Parsers::ProviderPaymentSchedules,
    }.freeze

    attr_accessor :funding_type, :month, :file
    attr_reader :funding_upload

    validates :funding_type, presence: true
    validates :month, presence: true
    validates :file, presence: true
    validate :file_contents, if: -> { file.present? && parser.present? }

    def save!
      return false unless valid?

      @funding_upload = FundingUpload.create!(
        funding_type:,
        month:,
        csv_data:,
      )
    end

  private

    def csv_data
      @csv_data ||= file.read
    end

    def parser
      PARSERS[funding_type]
    end

    def file_contents
      csv = CSV.parse(csv_data, headers: true)
      headers = csv.headers.map { |header| parser.normalise_header(header) }

      unrecognised_headers = headers - parser.expected_headers
      missing_headers = parser.required_headers - headers

      errors.add(:file, :unrecognised_headers, headers: unrecognised_headers.join(", ")) if unrecognised_headers.any?
      errors.add(:file, :missing_headers, headers: missing_headers.join(", ")) if missing_headers.any?

      (parser.required_headers - missing_headers).each do |header|
        rows = blank_rows(csv, header)
        errors.add(:file, :blank_values, header: header, rows: rows.join(", "), count: rows.size) if rows.any?
      end
    rescue CSV::MalformedCSVError
      errors.add(:file, :malformed)
    end

    def blank_rows(csv, header)
      csv.each.with_index(2).filter_map do |row, row_number|
        row_number if row.to_hash.transform_keys { |key| parser.normalise_header(key) }[header].blank?
      end
    end
  end
end

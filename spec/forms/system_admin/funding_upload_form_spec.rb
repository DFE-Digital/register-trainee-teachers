# frozen_string_literal: true

require "rails_helper"

module SystemAdmin
  describe FundingUploadForm, type: :model do
    subject { described_class.new }

    it { is_expected.to validate_presence_of(:funding_type) }
    it { is_expected.to validate_presence_of(:month) }
    it { is_expected.to validate_presence_of(:file) }

    describe "file contents" do
      subject(:form) { described_class.new(funding_type: funding_type, month: 1, file: file) }

      let(:file) { Rack::Test::UploadedFile.new(StringIO.new(csv), "text/csv", original_filename: "funding.csv") }

      FundingUpload.funding_types.each_key do |type|
        context "when the funding type is #{type}" do
          let(:funding_type) { type }
          let(:csv) { Rails.root.join("spec/support/fixtures/#{type.pluralize}.csv").read }

          it { is_expected.to be_valid }
        end
      end

      context "when the file starts with a BOM" do
        let(:funding_type) { "provider_trainee_summary" }
        let(:csv) { "﻿#{Rails.root.join('spec/support/fixtures/provider_trainee_summaries.csv').read}" }

        it { is_expected.to be_valid }
      end

      context "when the file has unrecognised column headings" do
        let(:funding_type) { "provider_payment_schedule" }
        let(:csv) { Rails.root.join("spec/support/fixtures/invalid_provider_payment_schedules.csv").read }

        it "adds errors for the unrecognised and missing headings" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly(
            "The selected file has column headings that are not recognised: Provider thingy, Augustus",
            "The selected file is missing the column headings: Provider ID",
          )
        end
      end

      context "when a training partner trainee summary has a blank description" do
        let(:funding_type) { "training_partner_trainee_summary" }
        let(:csv) { Rails.root.join("spec/support/fixtures/training_partner_trainee_summaries_with_blank_values.csv").read }

        it "adds an error with the row number" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly("Description is blank in row 2")
        end
      end

      context "when a payment schedule has a blank academic year and ID" do
        let(:funding_type) { "training_partner_payment_schedule" }
        let(:csv) { Rails.root.join("spec/support/fixtures/training_partner_payment_schedules_with_blank_values.csv").read }

        it "adds an error for each blank column" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly(
            "Academic year is blank in row 2",
            "Lead school URN is blank in row 3",
          )
        end
      end

      context "when a required column is missing" do
        let(:funding_type) { "provider_trainee_summary" }
        let(:csv) { Rails.root.join("spec/support/fixtures/provider_trainee_summaries_with_missing_column.csv").read }

        it "only reports the missing column" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly("The selected file is missing the column headings: Cohort Level")
        end
      end

      context "when the file is not a valid CSV" do
        let(:funding_type) { "provider_trainee_summary" }
        let(:csv) { Rails.root.join("spec/support/fixtures/provider_trainee_summaries_with_unclosed_quote.csv").read }

        it "adds a malformed error" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly("The selected file must be a CSV")
        end
      end
    end
  end
end

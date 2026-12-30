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
      let(:accreditation_ids) { %w[1111 2222 5635 5610 5660 5697] }
      let(:urns) { %w[131238 135438 105491 103527] }

      before do
        accreditation_ids.each { |accreditation_id| create(:provider, accreditation_id:) }
        urns.each { |urn| create(:school, urn:) }
      end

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

      context "when a provider trainee summary has a provider that is not in Register" do
        let(:funding_type) { "provider_trainee_summary" }
        let(:accreditation_ids) { %w[1111] }
        let(:csv) { Rails.root.join("spec/support/fixtures/provider_trainee_summaries.csv").read }

        it "adds an error with the provider" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly("Provider not found in Register: 2222")
        end
      end

      context "when a provider payment schedule has providers that are not in Register" do
        let(:funding_type) { "provider_payment_schedule" }
        let(:accreditation_ids) { %w[5635 5660] }
        let(:csv) { Rails.root.join("spec/support/fixtures/provider_payment_schedules.csv").read }

        it "lists each provider ID once" do
          expect(form).not_to be_valid
          expect(form.errors[:file]).to contain_exactly("Provider ID not found in Register: 5610, 5697")
        end
      end

      %w[training_partner_trainee_summary training_partner_payment_schedule].each do |type|
        context "when a #{type} has IDs that are not in Register" do
          let(:funding_type) { type }
          let(:accreditation_ids) { [] }
          let(:urns) { [] }
          let(:csv) { Rails.root.join("spec/support/fixtures/#{type.pluralize}.csv").read }

          it { is_expected.to be_valid }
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

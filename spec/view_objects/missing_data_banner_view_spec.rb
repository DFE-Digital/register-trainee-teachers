# frozen_string_literal: true

require "rails_helper"

describe MissingDataBannerView do
  include Rails.application.routes.url_helpers

  let(:missing_fields) { Submissions::MissingDataValidator.new(trainee:).missing_fields }

  subject { described_class.new(missing_fields, trainee).content }

  describe "#content" do
    context "when there is no missing data" do
      let(:trainee) { create(:trainee, :completed, :with_employing_school) }

      it "returns nothing" do
        expect(subject).to be_falsey
      end
    end

    context "when the trainee is missing data" do
      let(:trainee) { create(:trainee, :completed, :with_employing_school, :itt_start_date_in_the_past, field => nil) }

      let(:expected_display_name) { I18n.t("views.missing_data_view.missing_fields_mapping.#{field}") }
      let(:expected_html) do
        "<p class=\"govuk-body govuk-!-margin-bottom-2\">You need to enter:</p><ul class=\"govuk-list govuk-list--bullet govuk-!-margin-bottom-0\"><li><a class=\"govuk-link\" href=\"#{expected_path}\">#{expected_display_name}</a></li></ul>"
      end

      context "and the trainee is not awaiting action" do
        let(:trainee) { create(:trainee, %i[recommended_for_award withdrawn awarded].sample, first_names: nil) }

        it "returns nothing" do
          expect(subject).to be_falsey
        end
      end

      context "first_names" do
        let(:field) { :first_names }
        let(:expected_path) { edit_trainee_personal_details_path(trainee) }

        it "returns the link to the form containing the missing data" do
          expect(subject).to include(expected_html)
        end
      end

      context "funding_eligibility", feature_funding_eligibility_step: true do
        let(:trainee) { create(:trainee, :completed, :provider_led_postgrad, :with_employing_school, :itt_start_date_in_the_past, funding_eligibility: nil) }
        let(:expected_path) { edit_trainee_funding_funding_eligibility_path(trainee) }

        it "returns the link to the form containing the missing data" do
          expect(subject).to include(%(<a class="govuk-link" href="#{expected_path}">Funding eligibility</a>))
        end
      end

      context "custom_applying_for_grant on the early years postgrad route", feature_funding_eligibility_step: true do
        let(:trainee) do
          create(:trainee, :completed, :early_years_postgrad, :with_employing_school, :itt_start_date_in_the_past,
                 funding_eligibility: :eligible, applying_for_grant: nil, applying_for_bursary: true, bursary_tier: :tier_one)
        end
        let(:expected_path) { edit_trainee_funding_funding_eligibility_path(trainee) }

        before do
          AcademicCycle.current || create(:academic_cycle, :current)
          allocation_subject = create(:allocation_subject, name: AllocationSubjects::EARLY_YEARS_ITT)
          create(:subject_specialism, allocation_subject: allocation_subject, name: CourseSubjects::EARLY_YEARS_TEACHING)
          trainee.set_early_years_course_details
          trainee.save!
          funding_method = create(:funding_method, :grant, training_route: :early_years_postgrad, amount: 7_000, academic_cycle: trainee.start_academic_cycle)
          create(:funding_method_subject, funding_method:, allocation_subject:)
          trainee.reload
        end

        it "links to the funding eligibility page, where the grant is asked" do
          expect(subject).to include(%(<a class="govuk-link" href="#{expected_path}">Funding method</a>))
        end
      end

      context "trainee_start_date" do
        let(:field) { :trainee_start_date }
        let(:expected_path) { edit_trainee_start_date_path(trainee) }

        it "returns the link to the form containing the missing data" do
          expect(subject).to include(expected_html)
        end

        it "displays the default (mandatory fields) title" do
          I18n.t("views.missing_data_banner_view.header.optional_only", award_type: trainee.award_type)
        end
      end

      context "placements" do
        let(:trainee) { create(:trainee, :completed, :with_employing_school, :itt_start_date_in_the_past, :trn_received) }

        it "returns the link to the form containing the missing data" do
          allow(trainee).to receive(:requires_placements?).and_return(true)
          expect(subject.to_s).to include("Placements")
        end

        it "displays the default (mandatory fields) title" do
          allow(trainee).to receive(:requires_placements?).and_return(true)
          banner = described_class.new(missing_fields, trainee)
          expect(banner.header).to eq(
            "You need to give additional details before you can change status of the trainee for #{trainee.award_type}",
          )
        end
      end
    end
  end
end

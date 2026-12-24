# frozen_string_literal: true

require "rails_helper"

module Funding
  describe FormValidator do
    subject { described_class.new(trainee) }

    describe "validations" do
      context "when no bursary would be available" do
        let(:trainee) { build(:trainee) }
        let(:training_initiative_form) { instance_double(Funding::TrainingInitiativesForm, fields: nil, training_initiative: nil) }
        let(:bursary_form) { instance_double(Funding::BursaryForm, fields: nil, valid?: true) }

        before do
          allow(Funding::TrainingInitiativesForm).to receive(:new).and_return(training_initiative_form)
          allow(Funding::BursaryForm).to receive(:new).and_return(bursary_form)
        end

        context "when TrainingInitiativesForm is valid" do
          before do
            allow(training_initiative_form).to receive(:valid?).and_return(true)
          end

          it { is_expected.to be_valid }
        end

        context "when TrainingInitiativesForm is invalid" do
          before do
            allow(training_initiative_form).to receive(:valid?).and_return(false)
          end

          it "returns an error for the training_initiative key" do
            subject.valid?

            expect(subject.errors[:training_initiative]).to include(
              I18n.t(
                "activemodel.errors.models.funding/form_validator.attributes.training_initiative.blank",
              ),
            )
          end
        end
      end

      context "when the funding eligibility step is enabled", feature_funding_eligibility_step: true do
        let(:training_initiative_form) { instance_double(Funding::TrainingInitiativesForm, fields: nil, training_initiative: nil, valid?: true) }

        before do
          allow(Funding::TrainingInitiativesForm).to receive(:new).and_return(training_initiative_form)
        end

        context "without a funding eligibility" do
          let(:trainee) { build(:trainee, :provider_led_postgrad, funding_eligibility: nil) }

          it "returns an error for the funding_eligibility key" do
            subject.valid?

            expect(subject.errors[:funding_eligibility]).to include("Select the funding eligibility for this trainee")
          end
        end

        context "without a funding eligibility on a route with no funding" do
          let(:trainee) { build(:trainee, :assessment_only, funding_eligibility: nil) }

          it "does not return an error for the funding_eligibility key" do
            subject.valid?

            expect(subject.errors[:funding_eligibility]).to be_empty
          end
        end

        context "with a trainee who is not eligible" do
          let(:academic_cycle) { create(:academic_cycle) }
          let(:trainee) do
            build(:trainee,
                  funding_eligibility: :not_eligible,
                  applying_for_bursary: true,
                  training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
                  start_academic_cycle: academic_cycle)
          end

          it { is_expected.to be_valid }
        end
      end

      context "when tiered bursary is available" do
        let(:trainee) { create(:trainee, :early_years_postgrad) }
        let(:training_initiative_form) { instance_double(Funding::TrainingInitiativesForm, fields: nil, training_initiative: nil, valid?: true) }

        before do
          allow(Funding::TrainingInitiativesForm).to receive(:new).and_return(training_initiative_form)
        end

        it { is_expected.not_to be_valid }

        context "and a tier has been selected" do
          let(:trainee) { create(:trainee, :early_years_postgrad, :with_tiered_bursary) }

          it { is_expected.to be_valid }
        end

        context "and no bursary has been selected" do
          let(:trainee) { create(:trainee, :early_years_postgrad, applying_for_bursary: false) }

          it { is_expected.to be_valid }
        end
      end

      context "when funding method is available" do
        let(:allocation_subject) { create(:allocation_subject) }
        let(:subject_specialism) { create(:subject_specialism, allocation_subject:) }

        let(:trainee) do
          create(:trainee,
                 :with_start_date,
                 :with_study_mode_and_course_dates,
                 training_route: funding_method.training_route.to_sym,
                 course_subject_one: subject_specialism.name,
                 course_allocation_subject: allocation_subject)
        end

        let(:training_initiative_form) { instance_double(Funding::TrainingInitiativesForm, fields: nil, training_initiative: nil) }
        let(:bursary_form) do
          instance_double(Funding::BursaryForm, fields: nil, applying_for_bursary: nil, applying_for_grant: nil)
        end

        before do
          create(:funding_method_subject, allocation_subject:, funding_method:)
          allow(Funding::TrainingInitiativesForm).to receive(:new).and_return(training_initiative_form)
          allow(Funding::BursaryForm).to receive(:new).and_return(bursary_form)
        end

        %i[bursary grant].each do |funding_type|
          context "when funding type #{funding_type} is available" do
            let(:funding_method) { create(:funding_method, funding_type, training_route: :provider_led_postgrad) }

            context "when TrainingInitiativesForm is valid" do
              before do
                allow(training_initiative_form).to receive(:valid?).and_return(true)
              end

              context "and BursaryForm is valid" do
                before do
                  allow(bursary_form).to receive(:valid?).and_return(true)
                end

                it { is_expected.to be_valid }
              end

              context "and BursaryForm is invalid" do
                before do
                  allow(bursary_form).to receive(:valid?).and_return(false)
                end

                let(:applying_for_funding_type_error_key) { :"applying_for_#{funding_type}" }
                let(:applying_for_funding_type_error_message_key) do
                  "activemodel.errors.models.funding/form_validator.attributes.#{applying_for_funding_type_error_key}.inclusion"
                end

                it "returns an error for the applying_for_#{funding_type} key" do
                  subject.valid?

                  expect(subject.errors[applying_for_funding_type_error_key]).to include(
                    I18n.t(applying_for_funding_type_error_message_key),
                  )
                end
              end
            end

            context "when TrainingInitiativesForm is invalid" do
              before do
                allow(training_initiative_form).to receive(:valid?).and_return(false)
              end

              context "and BursaryForm is valid" do
                before do
                  allow(bursary_form).to receive(:valid?).and_return(true)
                end

                it "returns an error for the training_initiative key" do
                  subject.valid?

                  expect(subject.errors[:training_initiative]).to include(
                    I18n.t(
                      "activemodel.errors.models.funding/form_validator.attributes.training_initiative.blank",
                    ),
                  )
                end
              end

              context "and BursaryForm is invalid" do
                before do
                  allow(bursary_form).to receive(:valid?).and_return(false)
                end

                let(:applying_for_funding_type_error_key) { :"applying_for_#{funding_type}" }
                let(:applying_for_funding_type_error_message_key) do
                  "activemodel.errors.models.funding/form_validator.attributes.#{applying_for_funding_type_error_key}.inclusion"
                end

                it "returns errors for the training_initiative and the applying_for_#{funding_type} key" do
                  subject.valid?

                  expect(subject.errors[applying_for_funding_type_error_key]).to include(
                    I18n.t(applying_for_funding_type_error_message_key),
                  )
                  expect(subject.errors[:training_initiative]).to include(
                    I18n.t(
                      "activemodel.errors.models.funding/form_validator.attributes.training_initiative.blank",
                    ),
                  )
                end
              end
            end
          end
        end

        context "when grant and tiered bursary are available" do
          let(:grant_and_tiered_bursary_form) do
            instance_double(Funding::GrantAndTieredBursaryForm, fields: nil, applying_for_bursary: nil, applying_for_grant: nil)
          end
          let(:funding_manager) do
            instance_double(
              FundingManager,
              applicable_available_funding: :grant_and_tiered_bursary,
              can_apply_for_funding_type?: true,
            )
          end
          let(:funding_method) { create(:funding_method, :bursary, training_route: :provider_led_postgrad) }

          before do
            allow(Funding::GrantAndTieredBursaryForm).to receive(:new).and_return(grant_and_tiered_bursary_form)
            allow(FundingManager).to receive(:new).and_return(funding_manager)
          end

          context "when TrainingInitiativesForm is valid" do
            before do
              allow(training_initiative_form).to receive(:valid?).and_return(true)
            end

            context "and GrantAndTieredBursaryForm is valid" do
              it "is valid" do
                expect(grant_and_tiered_bursary_form).to receive(:valid?).and_return(true).at_least(:once)
                expect(subject).to be_valid
              end
            end
          end
        end
      end
    end

    describe "#missing_fields" do
      let(:trainee) { build(:trainee) }

      subject { described_class.new(trainee).missing_fields }

      context "when valid" do
        let(:trainee) { build(:trainee, :with_funding, applying_for_bursary: false) }

        it { is_expected.to eq([[]]) }
      end

      context "with invalid TrainingInitiativesForm form" do
        it { is_expected.to eq([[:training_initiative]]) }
      end

      context "with invalid TrainingInitiativesForm and Bursary form" do
        before do
          allow(FundingManager).to receive(:new).with(trainee, funding_eligibility: nil).and_return(double(can_apply_for_bursary?: true, applicable_available_funding: :bursary))
        end

        it { is_expected.to eq([%i[training_initiative funding_type]]) }
      end

      context "when the funding eligibility step is enabled", feature_funding_eligibility_step: true do
        context "without a funding eligibility" do
          let(:trainee) { build(:trainee, :provider_led_postgrad, :with_funding, applying_for_bursary: false, funding_eligibility: nil) }

          it { is_expected.to eq([[:funding_eligibility]]) }
        end

        context "without a funding eligibility on a route with no funding" do
          let(:trainee) { build(:trainee, :assessment_only, :with_funding, applying_for_bursary: false, funding_eligibility: nil) }

          it { is_expected.to eq([[]]) }
        end
      end
    end

    context "with a registered early years postgrad trainee", feature_funding_eligibility_step: true do
      let(:trainee) do
        create(:trainee,
               :early_years_postgrad,
               :submitted_for_trn,
               :with_valid_itt_start_date,
               funding_eligibility: :eligible,
               applying_for_grant: false,
               applying_for_bursary: true,
               bursary_tier: :tier_one,
               training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative])
      end

      before do
        AcademicCycle.current || create(:academic_cycle, :current)
        allocation_subject = create(:allocation_subject, name: AllocationSubjects::EARLY_YEARS_ITT)
        create(:subject_specialism, allocation_subject: allocation_subject, name: CourseSubjects::EARLY_YEARS_TEACHING)
        trainee.set_early_years_course_details
        trainee.save!
        funding_method = create(:funding_method, :grant, training_route: :early_years_postgrad, amount: 7_000, academic_cycle: trainee.start_academic_cycle)
        create(:funding_method_subject, funding_method:, allocation_subject:)
        EligibilityForm.new(trainee, params: { funding_eligibility: "eligible", custom_applying_for_grant: "yes" }).stash_or_save!
      end

      describe "#applying_for_grant" do
        it "returns the grant answer stashed on the funding eligibility page" do
          expect(described_class.new(trainee.reload).applying_for_grant).to be(true)
        end

        context "when the funding eligibility step is disabled", feature_funding_eligibility_step: false do
          it "returns the grant answer stashed on the bursary page" do
            GrantAndTieredBursaryForm.new(trainee, params: { custom_applying_for_grant: "no", custom_bursary_tier: "tier_one" }).stash_or_save!

            expect(described_class.new(trainee.reload).applying_for_grant).to be(false)
          end
        end
      end

      describe "#save!" do
        it "keeps the grant answer changed on the funding eligibility page" do
          described_class.new(trainee.reload).save!

          expect(trainee.reload.applying_for_grant).to be(true)
        end
      end
    end
  end
end

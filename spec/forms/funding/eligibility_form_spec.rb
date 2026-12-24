# frozen_string_literal: true

require "rails_helper"

module Funding
  describe EligibilityForm, type: :model do
    let(:params) { {} }
    let(:trainee) { create(:trainee, funding_eligibility: "eligible") }
    let(:form_store) { class_double(FormStore) }

    subject { described_class.new(trainee, params: params, store: form_store) }

    before do
      allow(form_store).to receive(:get)
    end

    describe "validations" do
      it { is_expected.to validate_presence_of(:funding_eligibility) }
      it { is_expected.to validate_inclusion_of(:funding_eligibility).in_array(FUNDING_ELIGIBILITIES.values) }

      context "with an answer that isn't yes or no" do
        let(:params) { { funding_eligibility: "maybe" } }

        it "asks to select the funding eligibility" do
          subject.validate

          expect(subject.errors[:funding_eligibility]).to contain_exactly("Select the funding eligibility for this trainee")
        end
      end
    end

    describe "#stash" do
      it "uses FormStore to temporarily save the fields under a key combination of trainee ID and funding_eligibility" do
        expect(form_store).to receive(:set).with(trainee.id, :funding_eligibility, subject.fields)

        subject.stash
      end
    end

    describe "#save!", feature_funding_eligibility_step: true do
      let(:eligibility) { FUNDING_ELIGIBILITIES[:not_eligible] }

      before do
        allow(form_store).to receive(:get).and_return({ "funding_eligibility" => eligibility })
        allow(form_store).to receive(:set).with(trainee.id, :funding_eligibility, nil)
      end

      it "takes any data from the form store and saves it to the database" do
        expect { subject.save! }.to change(trainee, :funding_eligibility).to(eligibility)
      end

      context "when funding eligibility is eligible" do
        let(:trainee) do
          create(:trainee,
                 funding_eligibility: "eligible",
                 applying_for_bursary: true,
                 applying_for_scholarship: false,
                 applying_for_grant: true,
                 bursary_tier: :tier_one)
        end
        let(:eligibility) { FUNDING_ELIGIBILITIES[:eligible] }

        it "preserves the funding method fields" do
          subject.save!

          expect(trainee.reload).to have_attributes(
            applying_for_bursary: true,
            applying_for_scholarship: false,
            applying_for_grant: true,
            bursary_tier: "tier_one",
          )
        end
      end

      context "when funding eligibility changes to not eligible" do
        let(:academic_cycle) { create(:academic_cycle, :current) }
        let(:eligibility) { FUNDING_ELIGIBILITIES[:not_eligible] }

        context "with a subject outside the fund code exception" do
          let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::BIOLOGY) }
          let(:trainee) do
            create(:trainee,
                   funding_eligibility: "eligible",
                   course_allocation_subject: allocation_subject,
                   start_academic_cycle: academic_cycle,
                   applying_for_bursary: true,
                   applying_for_scholarship: false,
                   applying_for_grant: true,
                   bursary_tier: :tier_one)
          end

          it "clears the funding method fields" do
            subject.save!

            expect(trainee.reload).to have_attributes(
              applying_for_bursary: nil,
              applying_for_scholarship: nil,
              applying_for_grant: nil,
              bursary_tier: nil,
            )
          end

          it "syncs the HESA funding method to none" do
            trainee.create_hesa_trainee_detail!(funding_method: Hesa::CodeSets::BursaryLevels::TIER_ONE)

            subject.save!

            expect(trainee.reload.hesa_trainee_detail.funding_method).to eq(Hesa::CodeSets::BursaryLevels::NONE)
          end
        end

        context "with a subject in the fund code exception" do
          let(:academic_cycle) { AcademicCycle.for_year(2026) || create(:academic_cycle, cycle_year: 2026) }
          let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::PHYSICS) }
          let(:trainee) do
            create(:trainee,
                   funding_eligibility: "eligible",
                   course_allocation_subject: allocation_subject,
                   itt_start_date: academic_cycle.start_date,
                   applying_for_bursary: true,
                   bursary_tier: :tier_one)
          end

          it "preserves the funding method fields" do
            subject.save!

            expect(trainee.reload).to have_attributes(
              applying_for_bursary: true,
              bursary_tier: "tier_one",
            )
          end
        end
      end
    end

    describe "the early years postgrad grant question", feature_funding_eligibility_step: true do
      let(:academic_cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
      let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::EARLY_YEARS_ITT) }
      let(:trainee) do
        create(:trainee,
               training_route: :early_years_postgrad,
               funding_eligibility: "eligible",
               course_allocation_subject: allocation_subject,
               itt_start_date: academic_cycle.start_date)
      end

      before { allow(form_store).to receive(:set) }

      context "with a grant for the route" do
        before do
          funding_method = create(:funding_method, :grant, training_route: :early_years_postgrad, amount: 7_000, academic_cycle: trainee.start_academic_cycle)
          create(:funding_method_subject, funding_method:, allocation_subject:)
        end

        it "requires the grant question to be answered" do
          form = described_class.new(trainee, params: { funding_eligibility: "eligible" }, store: form_store)

          expect(form.grant_question?).to be(true)
          expect(form).not_to be_valid
          expect(form.errors[:custom_applying_for_grant]).to include("Select if the provider should be awarded a grant")
        end

        it "saves the grant answer" do
          form = described_class.new(trainee, params: { funding_eligibility: "eligible", custom_applying_for_grant: "yes" }, store: form_store)

          form.save!

          expect(trainee.reload.applying_for_grant).to be(true)
        end

        it "turns the grant answer into applying for the grant" do
          answers = [nil, "yes", "no"].map do |answer|
            described_class.new(trainee, params: { funding_eligibility: "eligible", custom_applying_for_grant: answer }, store: form_store).applying_for_grant
          end

          expect(answers).to eq([nil, true, false])
        end
      end

      context "without a grant for the route" do
        it "does not require or save the grant answer" do
          form = described_class.new(trainee, params: { funding_eligibility: "eligible", custom_applying_for_grant: "yes" }, store: form_store)

          expect(form.grant_question?).to be(false)
          expect(form).to be_valid

          form.save!

          expect(trainee.reload.applying_for_grant).to be_nil
        end
      end

      context "with a trainee who is not eligible" do
        it "does not ask the grant question and clears the grant" do
          form = described_class.new(trainee, params: { funding_eligibility: "not_eligible" }, store: form_store)

          expect(form.grant_question?).to be(false)

          form.save!

          expect(trainee.reload.applying_for_grant).to be_nil
        end
      end
    end
  end
end

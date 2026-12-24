# frozen_string_literal: true

require "rails_helper"

module Funding
  describe View do
    let(:data_model) { Funding::FormValidator.new(trainee) }
    let!(:current_academic_cycle) { create(:academic_cycle) }
    let!(:next_academic_cycle) { create(:academic_cycle, next_cycle: true) }
    let(:start_academic_cycle) { next_academic_cycle }

    before { render_inline(View.new(data_model: trainee, editable: true)) }

    context "early years graduate entry" do
      let(:bursary_tier) { BURSARY_TIERS.keys.first }

      context "trainee with grant and tiered bursary" do
        let(:trainee) do
          create(:trainee, :with_grant_and_tiered_bursary, start_academic_cycle:, applying_for_grant:, applying_for_bursary:, bursary_tier:)
        end

        context "applying without grant and with tiered bursary" do
          let(:applying_for_grant) { false }
          let(:applying_for_bursary) { true }

          it "renders grant text" do
            expect(rendered_content).to have_text("Not grant funded")
          end

          it "renders tiered bursary text" do
            expect(rendered_content).to have_text("Applied for Tier 1")
            expect(rendered_content).to have_text("£5,000 estimated bursary")
          end
        end

        context "applying with grant and with tiered bursary" do
          let(:applying_for_grant) { true }
          let(:applying_for_bursary) { true }

          it "renders grant text" do
            expect(rendered_content).to have_text("Grant applied for")
            expect(rendered_content).to have_text("£5,000 estimated grant")
          end

          it "renders tiered bursary text" do
            expect(rendered_content).to have_text("Applied for Tier 1")
            expect(rendered_content).to have_text("£5,000 estimated bursary")
          end

          context "applying without grant and without tiered bursary" do
            let(:applying_for_grant) { false }
            let(:applying_for_bursary) { false }
            let(:bursary_tier) { nil }

            it "renders grant text" do
              expect(rendered_content).to have_text("Not grant funded")
            end

            it "renders tiered bursary text" do
              expect(rendered_content).to have_text("Not funded")
            end
          end
        end
      end

      context "trainee with tiered bursary" do
        let(:trainee) do
          create(:trainee, :early_years_postgrad, :with_tiered_bursary, start_academic_cycle:, bursary_tier:)
        end

        it "does not renders grant text" do
          expect(rendered_content).not_to have_text("grant")
        end

        it "renders tiered bursary text" do
          expect(rendered_content).to have_text("Applied for Tier 1")
          expect(rendered_content).to have_text("£5,000 estimated bursary")
        end
      end
    end

    context "on opt-in (undergrad) route" do
      let(:state) { :draft }
      let(:route) { "opt_in_undergrad" }
      let(:training_initiative) { ROUTE_INITIATIVES_ENUMS.keys.first }
      let(:trainee) do
        build(:trainee,
              state,
              :with_start_date,
              :with_study_mode_and_course_dates,
              training_initiative: training_initiative,
              training_route: route,
              start_academic_cycle: start_academic_cycle,
              applying_for_bursary: true,
              course_subject_one: subject_specialism.name)
      end

      let(:subject_specialism) { create(:subject_specialism, name: AllocationSubjects::MATHEMATICS) }
      let(:amount) { 9000 }
      let(:funding_method) do
        create(
          :funding_method,
          training_route: route,
          amount: amount,
          academic_cycle: start_academic_cycle,
        )
      end

      context "when there is a bursary available" do
        before do
          create(:funding_method_subject,
                 funding_method: funding_method,
                 allocation_subject: subject_specialism.allocation_subject)
          render_inline(View.new(data_model:))
        end

        it "renders if the trainee selects mathematics" do
          expect(rendered_content).to have_text("#{subject_specialism.allocation_subject.name} bursary")
          expect(rendered_content).to have_text("Worth up to £9,000")
        end
      end

      context "when there is no bursary available" do
        before do
          render_inline(View.new(data_model: trainee))
        end

        it "doesn't render if the trainee selects drama" do
          expect(rendered_content).not_to have_text("Worth up to")
        end
      end
    end

    context "assessment only route" do
      let(:state) { :draft }
      let(:route) { "assessment_only" }
      let(:training_initiative) { ROUTE_INITIATIVES_ENUMS.keys.first }

      let(:trainee) do
        build(:trainee,
              state,
              :with_start_date,
              :with_study_mode_and_course_dates,
              training_initiative: training_initiative,
              training_route: route,
              start_academic_cycle: start_academic_cycle,
              applying_for_bursary: applying_for_bursary,
              course_subject_one: course_subject_one)
      end

      let(:course_subject_one) { nil }
      let(:applying_for_bursary) { nil }

      describe "on training initiative" do
        let(:training_initiative) { ROUTE_INITIATIVES.keys.first }

        it "renders" do
          expect(rendered_content).to have_text(t("activerecord.attributes.trainee.training_initiatives.#{training_initiative}"))
        end

        it "has correct change link" do
          expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/training-initiative/edit")
        end

        describe "has no bursary" do
          before do
            create(:funding_method, academic_cycle: start_academic_cycle)
            render_inline(View.new(data_model:))
          end

          it "doesnt not render bursary row" do
            expect(rendered_content).not_to have_text("Worth up to")
          end

          context "and it non-draft" do
            let(:state) { :trn_received }

            before do
              render_inline(View.new(data_model: trainee))
            end

            it "renders bursary not available" do
              expect(rendered_content).to have_text("Not applicable")
            end
          end
        end

        describe "has bursary" do
          let(:trainee) {
            create(
              :trainee,
              :with_provider_led_bursary,
              funding_amount: 24000,
              applying_for_bursary: applying_for_bursary,
              start_academic_cycle: start_academic_cycle,
            )
          }

          before do
            render_inline(View.new(data_model: trainee, editable: true))
          end

          describe "bursary funded" do
            let(:applying_for_bursary) { true }

            it "renders" do
              expect(rendered_content).to have_text("#{trainee.course_allocation_subject.name} bursary")
              expect(rendered_content).to have_text("Worth up to £24,000")
            end

            it "has correct change link" do
              expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/bursary/edit")
            end
          end

          describe "not bursary funded" do
            let(:applying_for_bursary) { false }

            it "renders" do
              expect(rendered_content).to have_text("Not funded")
              expect(rendered_content).not_to have_text("Worth up to £24,000")
            end

            it "has correct change link" do
              expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/bursary/edit")
            end
          end
        end
      end

      describe "not on training initiative" do
        let(:training_initiative) { "no_initiative" }

        it "renders" do
          expect(rendered_content).to have_text(t("activerecord.attributes.trainee.training_initiatives.#{training_initiative}"))
        end

        it "has correct change links" do
          expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/training-initiative/edit")
        end
      end
    end

    context "with grant" do
      let(:trainee) { create(:trainee, :with_grant, funding_amount: 25000, applying_for_grant: applying_for_grant, start_academic_cycle: start_academic_cycle) }

      before do
        create(:funding_method, academic_cycle: start_academic_cycle)
        render_inline(View.new(data_model: trainee, editable: true))
      end

      context "when trainee applying_for_grant is true" do
        let(:applying_for_grant) { true }

        it "renders grant text" do
          expect(rendered_content).to have_text("#{trainee.course_allocation_subject.name} grant")
          expect(rendered_content).to have_text("Worth up to £25,000")
        end
      end

      context "when trainee applying_for_grant is false" do
        let(:applying_for_grant) { false }

        it "renders grant text" do
          expect(rendered_content).to have_text("Not grant funded")
        end

        it "has correct change link" do
          expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/bursary/edit", text: "Change")
        end
      end

      context "when trainee applying_for_grant is nil" do
        let(:applying_for_grant) { nil }

        it "renders grant text" do
          expect(rendered_content).to have_text("Funding method is missing")
        end

        it "has correct change link" do
          expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/bursary/edit", text: "Enter an answer")
        end
      end
    end

    context "with scholarship" do
      let(:trainee) do
        create(:trainee, :provider_led_postgrad, applying_for_scholarship: true, start_academic_cycle: start_academic_cycle).tap do |trainee|
          funding_method = create(:funding_method, training_route: :provider_led_postgrad, amount: 300_000, funding_type: FUNDING_TYPE_ENUMS[:scholarship], academic_cycle: trainee.start_academic_cycle)
          allocation_subject = create(:allocation_subject, funding_methods: [funding_method])
          trainee.course_allocation_subject = allocation_subject
        end
      end

      before do
        render_inline(View.new(data_model: trainee, editable: true))
      end

      it "renders scholarship text" do
        expect(rendered_content).to have_text("#{trainee.course_allocation_subject.name} scholarship")
        expect(rendered_content).to have_text("Worth up to £300,000")
      end
    end

    context "when trainee has a hesa record" do
      describe "applying for bursary row" do
        context "when applying for bursary" do
          let(:trainee) { create(:trainee, :imported_from_hesa, applying_for_bursary: true) }

          subject { rendered_content }

          it { is_expected.to have_text("Yes") }
        end

        context "when not applying for bursary" do
          let(:trainee) { create(:trainee, :imported_from_hesa, applying_for_bursary: false) }

          subject { rendered_content }

          it { is_expected.to have_text("No") }
        end
      end

      describe "fund code row" do
        let(:provider) { create(:provider, :hei) }

        context "when trainee has eligible funding eligibility" do
          let(:trainee) { create(:trainee, :imported_from_hesa, provider: provider, funding_eligibility: :eligible) }

          before { render_inline(View.new(data_model: trainee)) }

          it "renders the fund code with description" do
            expect(rendered_content).to have_text("Fund code")
            expect(rendered_content).to have_text("Eligible for funding from the DfE")
          end
        end

        context "when trainee has not eligible funding eligibility" do
          let(:trainee) { create(:trainee, :imported_from_hesa, provider: provider, funding_eligibility: :not_eligible) }

          before { render_inline(View.new(data_model: trainee)) }

          it "renders the fund code with description" do
            expect(rendered_content).to have_text("Fund code")
            expect(rendered_content).to have_text("Not fundable by funding council/body")
          end
        end

        context "when trainee has no funding eligibility" do
          let(:trainee) { create(:trainee, :imported_from_hesa, provider: provider, funding_eligibility: nil) }

          before { render_inline(View.new(data_model: trainee)) }

          it "renders fund code row with empty value" do
            expect(rendered_content).to have_text("Fund code")
            expect(rendered_content).to have_text("No fund code provided")
          end
        end
      end

      describe "hesa selected bursary level" do
        let(:trainee) { create(:trainee, :imported_from_hesa, applying_for_bursary: true) }
        let(:hesa_bursary_code) { trainee.hesa_students.first.bursary_level }

        it "renders the hesa bursary level along with the code" do
          expect(rendered_content).to have_text("#{hesa_bursary_code} - #{Hesa::CodeSets::BursaryLevels::VALUES[hesa_bursary_code]}")
        end
      end
    end

    context "when trainee belongs to an HEI provider" do
      describe "fund code row" do
        let(:provider) { create(:provider, :hei) }
        let(:trainee) { create(:trainee, :completed, provider: provider, funding_eligibility: :eligible) }

        it "renders the fund code with description" do
          expect(rendered_content).to have_text("Fund code")
          expect(rendered_content).to have_text("Eligible for funding from the DfE")
        end
      end
    end

    context "when trainee belongs to a SCITT provider" do
      describe "fund code row" do
        let(:provider) { create(:provider, :scitt) }

        context "with a previously answered funding eligibility" do
          let(:trainee) { create(:trainee, :completed, provider: provider, funding_eligibility: :eligible) }

          it "does not render the fund code row" do
            expect(rendered_content).not_to have_text("Fund code")
          end
        end

        context "without a funding eligibility" do
          let(:trainee) { create(:trainee, :completed, provider:) }

          it "does not render the fund code row" do
            expect(rendered_content).not_to have_text("Fund code")
          end
        end
      end
    end

    describe "when we don't know the funding rules for the trainee's cycle" do
      let(:trainee) { create(:trainee, :with_start_date, applying_for_bursary: true, start_academic_cycle: start_academic_cycle) }

      it "doesn't render the funding row" do
        expect(rendered_content).not_to have_text("Funding method")
      end
    end

    context "when the funding eligibility step is enabled", feature_funding_eligibility_step: true do
      let(:provider) { create(:provider, :hei) }
      let(:trainee) { create(:trainee, :provider_led_postgrad, :with_start_date, provider:, funding_eligibility:, start_academic_cycle:) }

      context "with an eligible trainee" do
        let(:funding_eligibility) { :eligible }

        it "renders the funding eligibility as Yes" do
          expect(rendered_content).to have_css(".funding-eligibility .govuk-summary-list__value", text: "Yes", exact_text: true)
        end

        it "has a link to change the funding eligibility" do
          expect(rendered_content).to have_link(href: "/trainees/#{trainee.slug}/funding/funding-eligibility/edit")
        end

        it "does not render the fund code row" do
          expect(rendered_content).not_to have_text("Fund code")
        end
      end

      context "with a trainee who is not eligible" do
        let(:funding_eligibility) { :not_eligible }

        it "renders the funding eligibility as No" do
          expect(rendered_content).to have_css(".funding-eligibility .govuk-summary-list__value", text: "No", exact_text: true)
        end
      end

      context "without a funding eligibility" do
        let(:funding_eligibility) { nil }

        it "renders the funding eligibility row" do
          expect(rendered_content).to have_css(".funding-eligibility")
        end
      end

      context "without a funding eligibility on a route with no funding" do
        let(:trainee) { create(:trainee, :assessment_only, :with_start_date, provider: provider, funding_eligibility: nil, start_academic_cycle: start_academic_cycle) }

        it "shows the funding eligibility as not applicable" do
          expect(rendered_content).to have_css(".funding-eligibility .govuk-summary-list__value", text: "Not applicable", exact_text: true)
        end

        it "does not link to the funding eligibility page" do
          expect(rendered_content).not_to have_link(href: "/trainees/#{trainee.slug}/funding/funding-eligibility/edit")
        end
      end

      context "with an early years postgrad trainee missing the grant answer" do
        let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::EARLY_YEARS_ITT) }
        let(:trainee) do
          create(:trainee,
                 :early_years_postgrad,
                 :with_start_date,
                 funding_eligibility: :eligible,
                 applying_for_grant: nil,
                 applying_for_bursary: true,
                 bursary_tier: :tier_one,
                 course_allocation_subject: allocation_subject,
                 start_academic_cycle: current_academic_cycle)
        end

        before do
          funding_method = create(:funding_method, :grant, training_route: :early_years_postgrad, amount: 7_000, academic_cycle: trainee.start_academic_cycle)
          create(:funding_method_subject, funding_method:, allocation_subject:)
          render_inline(View.new(data_model: trainee, editable: true))
        end

        it "links the missing funding method to the funding eligibility page, where the grant is asked" do
          expect(rendered_content).to have_css(".funding-method a[href^='/trainees/#{trainee.slug}/funding/funding-eligibility/edit']")
        end
      end

      context "with a stashed funding eligibility that differs from the saved one" do
        let(:allocation_subject) { create(:allocation_subject) }
        let(:subject_specialism) { create(:subject_specialism, allocation_subject:) }
        let(:funding_method) { create(:funding_method, :bursary, training_route: :provider_led_postgrad, academic_cycle: current_academic_cycle) }
        let(:trainee) do
          create(:trainee,
                 :with_start_date,
                 training_route: :provider_led_postgrad,
                 course_subject_one: subject_specialism.name,
                 course_allocation_subject: allocation_subject,
                 funding_eligibility: :eligible,
                 start_academic_cycle: current_academic_cycle)
        end
        let(:funding_eligibility_form) do
          instance_double(Funding::EligibilityForm, fields: nil, funding_eligibility: "not_eligible", valid?: true)
        end

        before do
          create(:funding_method_subject, funding_method:, allocation_subject:)
          allow(Funding::EligibilityForm).to receive(:new).and_return(funding_eligibility_form)
          render_inline(View.new(data_model: data_model, editable: true))
        end

        it "does not render the funding method row" do
          expect(rendered_content).to have_css(".funding-eligibility")
          expect(rendered_content).not_to have_text("Funding method")
        end
      end
    end
  end
end

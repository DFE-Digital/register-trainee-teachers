# frozen_string_literal: true

require "rails_helper"

describe FundingManager do
  let(:course_subject_one) { nil }
  let(:bursary_tier) { nil }
  let(:training_route) { :early_years_postgrad }
  let(:funding_manager) { described_class.new(trainee) }
  let(:trainee) do
    create(:trainee,
           :with_study_mode_and_course_dates,
           :with_course_allocation_subject,
           course_subject_one:,
           training_route:,
           bursary_tier:)
  end

  before do
    create(:academic_cycle, :current)
  end

  describe "#bursary_amount" do
    subject { funding_manager.bursary_amount }

    {
      tier_one: 5000,
      tier_two: 4000,
      tier_three: 2000,
    }.each do |tier, amount|
      context "the trainee bursary tier is set to #{tier.to_s.humanize}" do
        let(:bursary_tier) { tier }

        it "returns amount" do
          expect(subject).to be amount
        end
      end
    end

    context "there is no trainee bursary tier" do
      context "there is no specialism for training route" do
        it "returns nil" do
          expect(subject).to be_nil
        end
      end

      context "there is a specialism for training route" do
        let(:subject_specialism) { create(:subject_specialism) }
        let(:amount) { 24_000 }
        let(:funding_method) { create(:funding_method, training_route:, amount:) }

        before do
          create(:funding_method_subject, funding_method: funding_method, allocation_subject: subject_specialism.allocation_subject)
        end

        context "without trainee course subject one" do
          it "returns nil" do
            expect(subject).to be_nil
          end
        end

        context "with trainee course subject one" do
          let(:course_subject_one) { subject_specialism.name }

          it "returns amount" do
            expect(subject).to be amount
          end
        end
      end
    end
  end

  describe "#scholarship_amount" do
    subject { funding_manager.scholarship_amount }

    context "there is no specialism for training route" do
      it "returns nil" do
        expect(subject).to be_nil
      end
    end

    context "there is a specialism for training route" do
      let(:subject_specialism) { create(:subject_specialism) }
      let(:amount) { 9_000 }
      let(:funding_method) { create(:funding_method, :scholarship, training_route:, amount:) }

      before do
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: subject_specialism.allocation_subject)
      end

      context "without trainee course subject one" do
        it "returns nil" do
          expect(subject).to be_nil
        end
      end

      context "with trainee course subject one" do
        let(:course_subject_one) { subject_specialism.name }

        it "returns amount" do
          expect(subject).to be amount
        end
      end
    end
  end

  describe "#grant_amount" do
    subject { funding_manager.grant_amount }

    context "there is no specialism for training route" do
      it "returns nil" do
        expect(subject).to be_nil
      end
    end

    context "there is a specialism for training route" do
      let(:subject_specialism) { create(:subject_specialism) }
      let(:amount) { 9_000 }
      let(:funding_method) { create(:funding_method, :grant, training_route:, amount:) }

      before do
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: subject_specialism.allocation_subject)
      end

      context "without trainee course subject one" do
        it "returns nil" do
          expect(subject).to be_nil
        end
      end

      context "with trainee course subject one" do
        let(:course_subject_one) { subject_specialism.name }

        it "returns amount" do
          expect(subject).to be(amount)
        end
      end
    end
  end

  describe "#funding_guidance_url" do
    subject { funding_manager.funding_guidance_url }

    let(:academic_year) { trainee.start_academic_cycle.label.parameterize }

    context "when the training route is an early years route" do
      let(:training_route) { :early_years_postgrad }

      it "returns the early years funding guidance url for the academic year" do
        expect(subject).to eq(
          "https://www.gov.uk/guidance/early-years-initial-teacher-training-#{academic_year}-funding-guidance",
        )
      end
    end

    context "when the training route is not an early years route" do
      let(:training_route) { :provider_led_postgrad }

      it "returns the itt funding guidance url for the academic year" do
        expect(subject).to eq(
          "https://www.gov.uk/government/publications/funding-initial-teacher-training-itt/funding-initial-teacher-training-itt-academic-year-#{academic_year}",
        )
      end
    end
  end

  describe "#funding_available?" do
    subject { funding_manager.funding_available? }

    context "there is no specialism for training route" do
      it "returns false" do
        expect(subject).to be_falsey
      end
    end

    context "there is a specialism for training route" do
      let(:route) { trainee.training_route }
      let(:subject_specialism) { create(:subject_specialism) }
      let(:funding_method) { create(:funding_method, training_route: route) }

      before do
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: subject_specialism.allocation_subject)
      end

      it "returns true" do
        expect(subject).to be_truthy
      end

      context "funding type grant" do
        let(:funding_method) do
          create(:funding_method, :grant, training_route: route)
        end

        it "returns true" do
          expect(subject).to be_truthy
        end
      end
    end

    context "when academic year is nil for trainee" do
      let(:trainee_without_start_dates) { create(:trainee, training_route: :assessment_only) }
      let(:subject_specialism) { create(:subject_specialism) }
      let(:previous_academic_cycle) { create(:academic_cycle, previous_cycle: true) }
      let(:funding_manager) { described_class.new(trainee_without_start_dates) }

      before do
        allow(Trainees::SetAcademicCycles).to receive(:call) # deactivate so it doesn't override factories
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: subject_specialism.allocation_subject)
      end

      context "and the route is funded in another academic year" do
        let(:funding_method) { create(:funding_method, training_route: trainee_without_start_dates.training_route, academic_cycle: previous_academic_cycle) }

        it "returns true" do
          expect(subject).to be_truthy
        end
      end

      TRAINING_ROUTE_ENUMS.keys.reject { |x| x == :assessment_only }.map do |route|
        context "and the #{route} route is not funded in another academic year" do
          let(:funding_method) { create(:funding_method, training_route: route, academic_cycle: previous_academic_cycle) }

          it "returns false" do
            expect(subject).to be_falsey
          end
        end
      end
    end
  end

  describe "#can_apply_for_bursary?" do
    subject { funding_manager.can_apply_for_bursary? }

    context "training route early years postgrad" do
      let(:training_route) { :early_years_postgrad }

      it "returns true" do
        expect(subject).to be_truthy
      end
    end

    TRAINING_ROUTE_ENUMS.keys.reject { |x| x == :early_years_postgrad }.map do |route|
      let(:training_route) { route }

      context "training route #{route.to_s.humanize}" do
        it "returns false" do
          expect(subject).to be_falsey
        end

        context "with trainee course subject one" do
          let(:course_subject_one) { subject_specialism.name }
          let(:subject_specialism) { create(:subject_specialism) }
          let(:amount) { 24_000 }
          let(:funding_method) { create(:funding_method, training_route:, amount:) }

          before do
            create(:funding_method_subject,
                   funding_method: funding_method,
                   allocation_subject: subject_specialism.allocation_subject)
          end

          it { is_expected.to be_truthy }
        end
      end
    end
  end

  describe "#can_apply_for_tiered_bursary?" do
    subject { funding_manager.can_apply_for_tiered_bursary? }

    context "training route early years postgrad" do
      let(:training_route) { :early_years_postgrad }

      it "returns true" do
        expect(subject).to be_truthy
      end
    end

    TRAINING_ROUTE_ENUMS.keys.reject { |x| x == :early_years_postgrad }.map do |route|
      let(:training_route) { route }

      context "training route #{route.to_s.humanize}" do
        it "returns false" do
          expect(subject).to be_falsey
        end
      end
    end
  end

  describe "#applicable_available_funding" do
    subject { funding_manager.applicable_available_funding }

    context "training route early years postgrad" do
      let(:training_route) { :early_years_postgrad }

      it "returns grant_and_tiered_bursary" do
        expect(subject).to be(:grant_and_tiered_bursary)
      end
    end

    context "there is a specialism for training route" do
      let(:subject_specialism) { create(:subject_specialism) }
      let(:amount) { 9_000 }
      let(:funding_method) { create(:funding_method, :grant, training_route:, amount:) }
      let(:training_route) do
        TRAINING_ROUTE_ENUMS.keys.reject { |x| x == :early_years_postgrad }.sample
      end

      before do
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: subject_specialism.allocation_subject)
      end

      context "without trainee course subject one" do
        it "returns non_tiered_bursary" do
          expect(subject).to be(:non_tiered_bursary)
        end
      end

      context "with trainee course subject one" do
        let(:course_subject_one) { subject_specialism.name }

        it "returns grant" do
          expect(subject).to be(:grant)
        end
      end
    end
  end

  describe "#eligible_for_funding?" do
    subject { funding_manager.eligible_for_funding? }

    context "when the funding eligibility step is disabled", feature_funding_eligibility_step: false do
      let(:trainee) { create(:trainee, funding_eligibility: "not_eligible") }

      it { is_expected.to be true }
    end

    context "when the funding eligibility step is enabled", feature_funding_eligibility_step: true do
      context "with an eligible trainee" do
        let(:trainee) { create(:trainee, funding_eligibility: "eligible") }

        it { is_expected.to be true }
      end

      context "without a funding eligibility" do
        let(:trainee) { create(:trainee, funding_eligibility: nil) }

        it { is_expected.to be true }
      end

      context "with a trainee who is not eligible" do
        let(:specialism) { create(:subject_specialism, allocation_subject:) }
        let!(:academic_cycle) { AcademicCycle.for_year(cycle_year) || create(:academic_cycle, cycle_year:) }
        let(:trainee) do
          create(:trainee,
                 :with_study_mode_and_course_dates,
                 :with_course_allocation_subject,
                 course_subject_one: specialism.name,
                 itt_start_date: Date.new(cycle_year, 9, 1),
                 itt_end_date: Date.new(cycle_year + 1, 6, 30),
                 funding_eligibility: "not_eligible")
        end

        context "with a subject outside the fund code exception" do
          let(:cycle_year) { 2026 }
          let(:allocation_subject) { create(:allocation_subject) }

          it { is_expected.to be false }
        end

        context "with a fund code exception subject starting in 2025" do
          let(:cycle_year) { 2025 }
          let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::PHYSICS) }

          it { is_expected.to be true }
        end

        context "with a fund code exception subject starting in 2026" do
          let(:cycle_year) { 2026 }
          let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::PHYSICS) }

          it { is_expected.to be true }
        end

        context "with a fund code exception subject starting outside 2025 and 2026" do
          let(:cycle_year) { 2024 }
          let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::PHYSICS) }

          it { is_expected.to be false }
        end
      end
    end
  end

  context "when the funding eligibility step is enabled", feature_funding_eligibility_step: true do
    shared_context "trainee not eligible with funded subject" do
      let(:training_route) { :provider_led_postgrad }
      let(:specialism) { create(:subject_specialism) }
      let(:allocation_subject) { specialism.allocation_subject }
      let(:funding_method) { create(:funding_method, funding_type, training_route: training_route, amount: 24_000) }
      let(:funding_type) { :bursary }
      let(:trainee) do
        create(:trainee,
               :with_study_mode_and_course_dates,
               :with_course_allocation_subject,
               course_subject_one: specialism.name,
               training_route: training_route,
               funding_eligibility: "not_eligible")
      end

      before do
        create(:funding_method_subject, funding_method:, allocation_subject:)
      end
    end

    describe "#can_apply_for_bursary?" do
      subject { funding_manager.can_apply_for_bursary? }

      context "with a trainee who is not eligible" do
        include_context "trainee not eligible with funded subject"

        it { is_expected.to be false }
      end
    end

    describe "#can_apply_for_tiered_bursary?" do
      subject { funding_manager.can_apply_for_tiered_bursary? }

      context "with a trainee who is not eligible" do
        let(:trainee) do
          create(:trainee,
                 :with_study_mode_and_course_dates,
                 training_route: :early_years_postgrad,
                 funding_eligibility: "not_eligible")
        end

        it { is_expected.to be false }
      end
    end

    describe "#can_apply_for_funding_type?" do
      subject { funding_manager.can_apply_for_funding_type? }

      context "with a trainee who is not eligible" do
        include_context "trainee not eligible with funded subject"

        it { is_expected.to be false }
      end
    end

    describe "#can_apply_for_scholarship?" do
      subject { funding_manager.can_apply_for_scholarship? }

      context "with a trainee who is not eligible" do
        include_context "trainee not eligible with funded subject"

        let(:funding_type) { :scholarship }

        it { is_expected.to be false }
      end
    end

    describe "#can_apply_for_grant?" do
      subject { funding_manager.can_apply_for_grant? }

      context "with a trainee who is not eligible" do
        include_context "trainee not eligible with funded subject"

        let(:funding_type) { :grant }

        it { is_expected.to be false }
      end
    end
  end

  describe "#eligibility_content_key" do
    subject { funding_manager.eligibility_content_key }

    let(:trainee) { create(:trainee, training_route:) }

    context "with a bursary or scholarship route" do
      let(:training_route) { :provider_led_postgrad }

      it { is_expected.to be(:bursary_scholarship) }
    end

    %i[school_direct_salaried pg_teaching_apprenticeship].each do |route|
      context "with the #{route} route" do
        let(:training_route) { route }

        it { is_expected.to be(:grant) }
      end
    end

    context "with the early years postgrad route" do
      let(:training_route) { :early_years_postgrad }

      it { is_expected.to be(:training_bursary) }
    end

    context "with the early years salaried route" do
      let(:training_route) { :early_years_salaried }

      it { is_expected.to be(:training_grant) }
    end

    %i[assessment_only iqts hpitt_postgrad teach_learn_change].each do |route|
      context "with the #{route} route" do
        let(:training_route) { route }

        it { is_expected.to be(:no_funding) }
      end
    end

    %i[early_years_assessment_only early_years_undergrad].each do |route|
      context "with the #{route} route" do
        let(:training_route) { route }

        it { is_expected.to be(:no_funding_early_years) }
      end
    end

    context "with a subject" do
      let(:allocation_subject) { create(:allocation_subject) }
      let(:specialism) { create(:subject_specialism, allocation_subject:) }
      let(:trainee) do
        create(:trainee,
               :with_study_mode_and_course_dates,
               training_route: training_route,
               course_subject_one: specialism.name,
               course_allocation_subject: allocation_subject)
      end

      context "with no funding for the subject" do
        let(:training_route) { :provider_led_postgrad }

        before do
          funding_method = create(:funding_method, training_route: training_route, academic_cycle: trainee.start_academic_cycle)
          create(:funding_method_subject, funding_method: funding_method, allocation_subject: create(:allocation_subject))
        end

        it { is_expected.to be(:no_funding_subject) }
      end

      context "without funding for the academic year yet" do
        let(:training_route) { :provider_led_postgrad }

        it { is_expected.to be(:bursary_scholarship) }
      end

      context "with funding for the subject" do
        let(:training_route) { :provider_led_postgrad }

        before do
          funding_method = create(:funding_method, training_route: training_route, academic_cycle: trainee.start_academic_cycle)
          create(:funding_method_subject, funding_method:, allocation_subject:)
        end

        it { is_expected.to be(:bursary_scholarship) }
      end

      context "with the teacher degree apprenticeship route" do
        let(:training_route) { :teacher_degree_apprenticeship }

        context "with funding for the subject" do
          before do
            funding_method = create(:funding_method, :grant, training_route: training_route, academic_cycle: trainee.start_academic_cycle)
            create(:funding_method_subject, funding_method:, allocation_subject:)
          end

          it { is_expected.to be(:grant) }
        end

        context "without funding for the subject" do
          before do
            funding_method = create(:funding_method, :grant, training_route: training_route, academic_cycle: trainee.start_academic_cycle)
            create(:funding_method_subject, funding_method: funding_method, allocation_subject: create(:allocation_subject))
          end

          it { is_expected.to be(:no_funding_subject) }
        end

        context "without funding for the academic year yet" do
          it { is_expected.to be(:grant) }
        end
      end
    end

    context "with the teacher degree apprenticeship route without a subject" do
      let(:training_route) { :teacher_degree_apprenticeship }

      it { is_expected.to be(:no_funding) }
    end
  end

  describe "#no_funding?" do
    subject { funding_manager.no_funding? }

    let(:trainee) { create(:trainee, training_route:) }

    context "with a route that has no funding" do
      let(:training_route) { :assessment_only }

      it { is_expected.to be true }
    end

    context "with a route that has funding" do
      let(:training_route) { :provider_led_postgrad }

      it { is_expected.to be false }
    end
  end

  describe "#offer_exception_subject?" do
    subject { funding_manager.offer_exception_subject? }

    let(:specialism) { create(:subject_specialism, allocation_subject:) }
    let!(:academic_cycle) { AcademicCycle.for_year(FundCodeException::START_YEARS.last) || create(:academic_cycle, cycle_year: FundCodeException::START_YEARS.last) }
    let(:trainee) do
      create(:trainee,
             :with_course_allocation_subject,
             course_subject_one: specialism.name,
             itt_start_date: academic_cycle.start_date)
    end

    context "with a fund code exception subject" do
      let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::PHYSICS) }

      it { is_expected.to be true }
    end

    context "with any other subject" do
      let(:allocation_subject) { create(:allocation_subject) }

      it { is_expected.to be false }
    end
  end
end

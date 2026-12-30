# frozen_string_literal: true

require "rails_helper"

describe FundingHelper do
  include FundingHelper

  describe "#training_initiative_options" do
    let(:academic_cycle) { create(:academic_cycle, start_date: Date.new(year, 8, 1), end_date: Date.new(year + 1, 7, 31)) }
    let(:trainee) { create(:trainee, itt_start_date: Date.new(year, 9, 1), start_academic_cycle: academic_cycle) }

    context "when looking for 2022 initiatives" do
      let(:year) { 2022 }

      it "returns 2022-2023 initiatives" do
        expected_initiatives = %w[
          future_teaching_scholars
          maths_physics_chairs_programme_researchers_in_schools
          now_teach
          transition_to_teach
          troops_to_teachers
          veterans_teaching_undergraduate_bursary
        ]
        expect(training_initiative_options(trainee)).to match_array(expected_initiatives)
      end
    end

    context "when looking for 2023 initiatives" do
      let(:year) { 2023 }

      it "returns 2023-2024 initiatives" do
        expected_initiatives = %w[
          future_teaching_scholars
          international_relocation_payment
          now_teach
          transition_to_teach
          veterans_teaching_undergraduate_bursary
        ]
        expect(training_initiative_options(trainee)).to match_array(expected_initiatives)
      end
    end

    context "when looking for 2024 initiatives" do
      let(:year) { 2024 }

      it "returns 2024-2025 initiatives" do
        expected_initiatives = %w[
          international_relocation_payment
          now_teach
          veterans_teaching_undergraduate_bursary
        ]
        expect(training_initiative_options(trainee)).to match_array(expected_initiatives)
      end
    end

    context "when looking for 2025 initiatives" do
      let(:year) { 2025 }

      it "returns 2025-2026 initiatives" do
        expected_initiatives = %w[
          international_relocation_payment
          now_teach
          veterans_teaching_undergraduate_bursary
          primary_mathematics_specialist
        ]
        expect(training_initiative_options(trainee)).to match_array(expected_initiatives)
      end
    end

    context "when looking for 2026 initiatives" do
      let(:year) { 2026 }

      it "returns 2026-2027 initiatives" do
        expected_initiatives = %w[
          now_teach
          veterans_teaching_undergraduate_bursary
          primary_mathematics_specialist
        ]
        expect(training_initiative_options(trainee)).to match_array(expected_initiatives)
      end
    end

    context "when constant doesn't exist for the year" do
      let(:year) { 1999 }

      it "returns an empty array" do
        expect(training_initiative_options(trainee)).to be_empty
      end
    end
  end

  describe "#funding_options" do
    let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
    let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
    let(:progress) { Progress.new(course_details: true) }
    let(:trainee) do
      create(:trainee, :provider_led_postgrad, course_allocation_subject: mathematics, start_academic_cycle: cycle, progress: progress)
    end

    def split_funding_by_degree
      %i[relevant unrelated].each do |relevance|
        funding_method = create(:funding_method, training_route: trainee.training_route, funding_type: FUNDING_TYPE_ENUMS[:bursary],
                                                 academic_cycle: cycle, degree_relevance: relevance)
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: mathematics)
      end
    end

    it "is :funding_active when nothing is outstanding" do
      expect(funding_options(trainee)).to eq(:funding_active)
    end

    context "when course details aren't complete" do
      let(:progress) { Progress.new(course_details: false) }

      it "is :funding_inactive" do
        expect(funding_options(trainee)).to eq(:funding_inactive)
      end
    end

    context "when the funding depends on a degree that isn't ready" do
      before { split_funding_by_degree }

      it "is :funding_blocked with the degree hint" do
        expect(funding_options(trainee)).to eq(:funding_blocked)
        expect(funding_prerequisite_hint(trainee)).to eq("Complete the degree before adding funding")
      end

      it "is :funding_active once the trainee isn't a draft" do
        trainee.update!(state: :trn_received, trn: "1234567")

        expect(funding_options(trainee)).to eq(:funding_active)
      end
    end
  end
end

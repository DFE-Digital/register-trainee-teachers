# frozen_string_literal: true

require "rails_helper"

describe FundingManager do
  let(:current_cycle) { (AcademicCycle.current || create(:academic_cycle, :current)).tap { |cycle| cycle.update!(published: true) } }
  let(:allocation_subject) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
  let(:trainee) do
    build(:trainee, :provider_led_postgrad, course_allocation_subject: allocation_subject, start_academic_cycle: current_cycle)
  end
  let(:funding_manager) { described_class.new(trainee) }

  def add_funding(funding_type, student_finance_required:)
    funding_method = create(:funding_method, training_route: TRAINING_ROUTE_ENUMS[:provider_led_postgrad], funding_type: funding_type,
                                             amount: 20_000, academic_cycle: current_cycle, student_finance_required: student_finance_required)
    create(:funding_method_subject, funding_method:, allocation_subject:)
  end

  describe "#student_finance_required? and #student_finance_funding_word" do
    it "keeps today's sentence for funding added before the question was asked" do
      add_funding(:bursary, student_finance_required: nil)
      add_funding(:scholarship, student_finance_required: nil)

      expect(funding_manager.student_finance_required?).to be(true)
      expect(funding_manager.student_finance_funding_word).to eq("bursary or scholarship")
    end

    it "names both when the bursary and scholarship both require student finance" do
      add_funding(:bursary, student_finance_required: true)
      add_funding(:scholarship, student_finance_required: true)

      expect(funding_manager.student_finance_funding_word).to eq("bursary or scholarship")
    end

    it "names only the funding that requires student finance" do
      add_funding(:bursary, student_finance_required: false)
      add_funding(:scholarship, student_finance_required: true)

      expect(funding_manager.student_finance_required?).to be(true)
      expect(funding_manager.student_finance_funding_word).to eq("scholarship")
    end

    it "names the bursary when the subject only has a bursary" do
      add_funding(:bursary, student_finance_required: true)

      expect(funding_manager.student_finance_funding_word).to eq("bursary")
    end

    it "is not required when the funding says student finance does not apply" do
      add_funding(:bursary, student_finance_required: false)
      add_funding(:scholarship, student_finance_required: false)

      expect(funding_manager.student_finance_required?).to be(false)
    end
  end
end

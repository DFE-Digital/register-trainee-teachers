# frozen_string_literal: true

require "rails_helper"

module SystemAdmin
  describe PolicyClarificationAnswerForm do
    let(:academic_cycle) { AcademicCycle.next || create(:academic_cycle, next_cycle: true) }
    let(:note) { "Do self-funders need to qualify for student finance?" }
    let!(:record) { funding_method({ "student_finance" => note, "education_phase" => "Middle schools?" }) }
    let!(:added_with_it) { funding_method({ "student_finance" => note }) }
    let!(:different_note) { funding_method({ "student_finance" => "Another question" }) }

    def funding_method(clarifications, cycle: academic_cycle)
      create(:funding_method, academic_cycle: cycle, training_route: TRAINING_ROUTE_ENUMS[:provider_led_postgrad],
                              funding_method: "D", policy_clarifications: clarifications)
    end

    it "answers every record in the year with the same open question and note" do
      form = described_class.new(funding_method: record, question: "student_finance", answer: "yes")

      expect(form.records).to eq([record, added_with_it])
      expect(form.save).to be_truthy
      expect(record.reload).to have_attributes(student_finance_required: true, policy_clarifications: { "education_phase" => "Middle schools?" })
      expect(added_with_it.reload).to have_attributes(student_finance_required: true, policy_clarifications: {})
      expect(different_note.reload).to have_attributes(student_finance_required: nil, policy_clarifications: { "student_finance" => "Another question" })
    end

    it "leaves records in other years alone" do
      other_year = AcademicCycle.current || create(:academic_cycle, :current)
      elsewhere = funding_method({ "student_finance" => note }, cycle: other_year)

      described_class.new(funding_method: record, question: "student_finance", answer: "no").save
      expect(elsewhere.reload.policy_clarifications).to eq({ "student_finance" => note })
    end

    it "stores an education phase" do
      described_class.new(funding_method: record, question: "education_phase", answer: "both").save

      expect(record.reload).to have_attributes(education_phase: "both", policy_clarifications: { "student_finance" => note })
    end

    it "needs an answer the question offers" do
      form = described_class.new(funding_method: record, question: "education_phase", answer: "policy_clarification")

      expect(form.save).to be(false)
      expect(form.errors[:answer]).to eq(["Select an education phase"])
    end
  end
end

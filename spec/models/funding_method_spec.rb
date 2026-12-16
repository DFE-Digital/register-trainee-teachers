# frozen_string_literal: true

require "rails_helper"

describe FundingMethod do
  subject { create(:funding_method) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:training_route) }
    it { is_expected.to validate_inclusion_of(:training_route).in_array(TRAINING_ROUTE_ENUMS.values) }
    it { is_expected.to validate_presence_of(:amount) }
  end

  describe "associations" do
    it { is_expected.to belong_to(:academic_cycle) }
    it { is_expected.to have_many(:funding_method_subjects) }
    it { is_expected.to have_many(:allocation_subjects).through(:funding_method_subjects) }
  end

  describe "enums" do
    it { is_expected.to define_enum_for(:degree_relevance).with_values(relevant: 0, unrelated: 1).with_prefix(:degree).backed_by_column_of_type(:integer) }
    it { is_expected.to define_enum_for(:school_disadvantage).with_values(disadvantaged: 0, non_disadvantaged: 1).with_prefix(:school).backed_by_column_of_type(:integer) }
    it { is_expected.to define_enum_for(:education_phase).with_values(primary: 0, secondary: 1, both: 2, not_applicable: 3).with_prefix(true).backed_by_column_of_type(:integer) }
  end

  describe "policy clarifications" do
    it "accepts a note for each question that can be clarified" do
      method = build(:funding_method, policy_clarifications: { "education_phase" => "Middle schools?", "student_finance" => "Self-funders?" })

      expect(method).to be_valid
      expect(method).to be_policy_clarification_required
      expect(method.open_policy_questions).to eq(%w[education_phase student_finance])
    end

    it "rejects an unknown question or an empty note" do
      expect(build(:funding_method, policy_clarifications: { "amount" => "How much?" })).not_to be_valid
      expect(build(:funding_method, policy_clarifications: { "education_phase" => " " })).not_to be_valid
    end

    it "finds the records still needing clarification" do
      open_question = create(:funding_method, policy_clarifications: { "education_phase" => "Middle schools?" })
      create(:funding_method)

      expect(described_class.needing_policy_clarification).to contain_exactly(open_question)
    end
  end
end

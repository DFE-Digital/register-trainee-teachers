# frozen_string_literal: true

require "rails_helper"

module Funding
  describe RelevantDegreeListChange do
    let(:academic_cycle) { AcademicCycle.next || create(:academic_cycle, next_cycle: true) }
    let(:chemistry) { create(:allocation_subject, name: "Chemistry") }
    let(:biology) { create(:allocation_subject, name: "Biology") }
    let(:user) { create(:user) }
    let!(:kept) { mapping("100417") }
    let!(:removed) { mapping("101038") }
    let!(:other_subject) { mapping("101038", subject: biology) }

    def mapping(code, subject: chemistry)
      level_1_code, level_2_code = CahReference.cah_codes_for_hecos(code)
      create(:relevant_degree_mapping, academic_cycle: academic_cycle, allocation_subject: subject, hecos_code: code,
                                       cah_level_1_code: level_1_code, cah_level_2_code: level_2_code)
    end

    subject(:change) { described_class.new(academic_cycle: academic_cycle, allocation_subject: chemistry, hecos_codes: %w[100417 100413 100425 100417]) }

    it "works out what to add, remove and keep" do
      expect(change.to_add).to eq(%w[100413 100425])
      expect(change.to_remove).to eq([removed])
      expect(change.unchanged).to eq([kept])
      expect(change).to be_changes
    end

    it "lists removals first, then additions, then the rest, by CAH category and HECoS label" do
      expect(change.rows.map { |row| [row[:change], row[:hierarchy][:hecos_code], row[:reference]] }).to eq([
        [:remove, "101038", removed.reference],
        [:add, "100425", nil],
        [:add, "100413", nil],
        [:no_change, "100417", kept.reference],
      ])
    end

    it "makes the change, keeping the unchanged relevant degree and other subjects' lists" do
      expect(change.apply!(created_by: user)).to eq(added: 2, removed: 1)

      expect(RelevantDegreeMapping.where(allocation_subject: chemistry).pluck(:hecos_code, :cah_level_1_code, :cah_level_2_code))
        .to contain_exactly(%w[100417 CAH07 CAH07-02], %w[100413 CAH07 CAH07-02], %w[100425 CAH07 CAH07-01])
      expect(kept.reload).to be_present
      expect(other_subject.reload).to be_present
      expect(RelevantDegreeMapping.find_by(hecos_code: "100425").created_by).to eq(user)
    end

    it "has no changes when the list matches" do
      expect(described_class.new(academic_cycle: academic_cycle, allocation_subject: chemistry, hecos_codes: %w[100417 101038])).not_to be_changes
    end
  end
end

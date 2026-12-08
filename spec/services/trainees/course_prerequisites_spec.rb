# frozen_string_literal: true

require "rails_helper"

module Trainees
  describe CoursePrerequisites do
    def eytda_trainee(level_five_qualification:, complete:)
      build(:trainee, :early_years_teacher_degree_apprenticeship, level_five_qualification: level_five_qualification,
                                                                  progress: Progress.new(level_five_declaration: complete))
    end

    it "needs the Level 5 declaration first on the EYTDA route" do
      expect(described_class.missing(eytda_trainee(level_five_qualification: nil, complete: false))).to eq([:level_five_declaration])
    end

    it "needs the section marked as complete, not just answered" do
      expect(described_class.missing(eytda_trainee(level_five_qualification: true, complete: false))).to eq([:level_five_declaration])
    end

    it "needs an answer, even if the section is marked as complete" do
      expect(described_class.missing(eytda_trainee(level_five_qualification: nil, complete: true))).to eq([:level_five_declaration])
    end

    it "needs nothing once the section is complete" do
      expect(described_class.missing(eytda_trainee(level_five_qualification: false, complete: true))).to be_empty
    end

    it "needs nothing on other routes" do
      expect(described_class.missing(build(:trainee, :provider_led_postgrad))).to be_empty
    end
  end
end

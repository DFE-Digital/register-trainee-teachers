# frozen_string_literal: true

require "rails_helper"

module Funding
  describe CahReference do
    describe ".level_2_options" do
      it "returns the level 2 children of the given level 1 — not another category's" do
        options = described_class.level_2_options("CAH09") # mathematical sciences
        expect(options.map(&:first)).to all(start_with("CAH09-"))
        expect(options.map(&:last).join).to match(/Mathematical/i)
        expect(options.map(&:last).join).not_to match(/Medicine/i)
      end

      it "returns nothing for a blank or unknown level 1" do
        expect(described_class.level_2_options("")).to eq([])
        expect(described_class.level_2_options("NOPE")).to eq([])
      end
    end

    describe ".level_2_name" do
      it "names the correct category (regression: CAH09 is not Medicine)" do
        expect(described_class.level_2_name("CAH09-01")).to match(/Mathematical/i)
        expect(described_class.level_2_name("CAH01-01")).to match(/Medicine/i)
      end
    end

    describe ".hecos_options / .hecos_codes_for" do
      it "returns the HECoS codes under the given level 2" do
        codes = described_class.hecos_codes_for("CAH09-01")
        expect(codes).to be_present
        # a maths HECoS code sits under CAH09-01; a medicine one does not
        medicine_codes = described_class.hecos_codes_for("CAH01-01")
        expect(codes & medicine_codes).to be_empty
      end
    end

    describe ".cah_codes_for_hecos" do
      it "returns the CAH level 1 and level 2 codes a HECoS code sits under" do
        expect(described_class.cah_codes_for_hecos("100417")).to eq(%w[CAH07 CAH07-02])
        expect(described_class.cah_codes_for_hecos(" 100346 ")).to eq(%w[CAH03 CAH03-01])
      end

      it "agrees with the HECoS codes listed under the level 2" do
        expect(described_class.hecos_codes_for("CAH07-02")).to include("100417")
      end

      it "returns nil for a code the CAH does not map" do
        expect(described_class.cah_codes_for_hecos("999999")).to be_nil
        expect(described_class.cah_codes_for_hecos("")).to be_nil
      end
    end

    describe ".hierarchy_for" do
      it "returns the HECoS code with its CAH level 3, 2 and 1 code and label" do
        expect(described_class.hierarchy_for(" 100417 ")).to eq(
          hecos_code: "100417", hecos_label: "Chemistry", hecos_reference_label: "chemistry",
          cah_level_3_code: "CAH07-02-01", cah_level_3_name: "Chemistry",
          cah_level_2_code: "CAH07-02", cah_level_2_name: "Chemistry",
          cah_level_1_code: "CAH07", cah_level_1_name: "Physical Sciences"
        )
      end

      it "returns nil for a code the CAH does not map" do
        expect(described_class.hierarchy_for("999999")).to be_nil
        expect(described_class.hierarchy_for(nil)).to be_nil
      end
    end

    describe ".hecos_count_for_level_1" do
      it "counts the HECoS codes under a CAH level 1 category" do
        expect(described_class.hecos_count_for_level_1("CAH07")).to eq(52)
        expect(described_class.hecos_count_for_level_1("CAH10")).to eq(109)
      end
    end

    describe "label comparison" do
      it "ignores case and spacing" do
        expect(described_class.same_label?("engineering (non- specific)", "Engineering (Non-specific)")).to be(true)
        expect(described_class.same_label?("physics", "chemistry")).to be(false)
      end

      it "spots labels that differ only in spacing" do
        expect(described_class.spacing_difference?("engineering (non- specific)", "Engineering (Non-specific)")).to be(true)
        expect(described_class.spacing_difference?("physical sciences", "Physical Sciences")).to be(false)
      end
    end
  end
end

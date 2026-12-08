# frozen_string_literal: true

require "rails_helper"

module Schools
  describe EmployingSettingForm, type: :model do
    let(:trainee) { create(:trainee, :early_years_teacher_degree_apprenticeship, employing_school: nil, employing_school_name: nil) }
    let(:typed_in) do
      {
        employing_school_name: "Sunshine Day Nursery",
        employing_school_address_line_one: "12 Mill Lane",
        employing_school_town: "Harrogate",
        employing_school_postcode: "HG1 4QT",
      }
    end

    describe "nothing entered" do
      subject(:form) { described_class.new(trainee, params: {}) }

      it "asks for the setting" do
        expect(form).not_to be_valid
        expect(form.errors[:query]).to eq(["Enter the setting’s unique reference number (URN), name or postcode"])
      end
    end

    describe "a setting typed in" do
      subject(:form) { described_class.new(trainee, params: typed_in) }

      it { is_expected.to be_valid }

      it "needs the name, address line 1, town and postcode" do
        form = described_class.new(trainee, params: { employing_school_address_line_two: "Off the High Street" })
        expect(form).not_to be_valid
        expect(form.errors.messages.slice(:employing_school_name, :employing_school_address_line_one, :employing_school_town, :employing_school_postcode).values.flatten).to eq([
          "Enter the name of the employing setting",
          "Enter address line 1, typically the building and street",
          "Enter town or city",
          "Enter postcode",
        ])
        expect(form.errors[:query]).to be_empty
      end

      it "needs a real postcode" do
        form = described_class.new(trainee, params: typed_in.merge(employing_school_postcode: "not a postcode"))
        expect(form).not_to be_valid
        expect(form.errors[:employing_school_postcode]).to include("Enter a real postcode")
      end

      it "takes an Ofsted URN in letters and numbers" do
        expect(described_class.new(trainee, params: typed_in.merge(employing_school_urn: "EY123456"))).to be_valid

        form = described_class.new(trainee, params: typed_in.merge(employing_school_urn: "EY-123"))
        expect(form).not_to be_valid
        expect(form.errors[:employing_school_urn]).to eq(["Enter a URN using only letters and numbers"])
      end

      it "opens the not listed section" do
        expect(form.open_details?).to be(true)
      end

      it "saves the setting as applicable, without a school" do
        trainee.update!(employing_school_not_applicable: true)
        form.save!
        expect(trainee.reload).to have_attributes(employing_school_not_applicable: false, employing_school_id: nil,
                                                  employing_school_name: "Sunshine Day Nursery", employing_school_town: "Harrogate")
      end
    end

    describe "a setting found in the search" do
      let(:school) { create(:school, name: "Little Acorns Nursery School", urn: "107823") }

      subject(:form) { described_class.new(trainee, params: { employing_school_id: school.id.to_s }) }

      it { is_expected.to be_valid }

      it "doesn't ask for its address" do
        expect(form.errors[:employing_school_address_line_one]).to be_empty
        expect(form.open_details?).to be(false)
      end

      it "saves the school and clears any setting typed in before" do
        trainee.update!(typed_in)
        form.save!
        expect(trainee.reload).to have_attributes(employing_school_id: school.id, employing_school_name: nil, employing_school_address_line_one: nil)
      end
    end

    describe "a search" do
      it "goes to the results when it's long enough" do
        expect(described_class.new(trainee, params: { query: "Acorn" }).needs_search_results?).to be(true)
        expect(described_class.new(trainee, params: { query: "A" }).needs_search_results?).to be(false)
      end
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

module SystemAdmin
  describe RelevantDegreeBulkForm do
    let(:academic_cycle) { AcademicCycle.next || create(:academic_cycle, next_cycle: true) }
    let!(:chemistry) { create(:allocation_subject, name: "Chemistry") }
    let(:chemistry_file) { Rails.root.join("spec/fixtures/files/relevant_degrees/Chemistry - relevant degrees.csv") }
    let(:header) { "HECoS Code,HECoS Label,CAH3 Code,CAH3 Label,CAH2 Code,CAH2 Label,CAH1 Code,CAH1 Label" }

    def csv_file(content, name: "relevant-degrees.csv")
      Rack::Test::UploadedFile.new(StringIO.new(content), "text/csv", original_filename: name)
    end

    def form(content, subject: chemistry, name: "relevant-degrees.csv")
      described_class.new(academic_year: academic_cycle.start_year, allocation_subject_id: subject&.id, file: csv_file(content, name:))
    end

    def first_error(content)
      bulk = form(content)
      expect(bulk).to be_valid
      bulk.row_errors.first&.fetch(:error)
    end

    context "with the Chemistry file" do
      subject(:bulk) do
        described_class.new(academic_year: academic_cycle.start_year,
                            file: Rack::Test::UploadedFile.new(chemistry_file, "text/csv"))
      end

      it "takes the ITT subject from the file name and accepts every row" do
        expect(bulk).to be_valid
        expect(bulk.allocation_subject).to eq(chemistry)
        expect(bulk.row_errors).to be_empty
        expect(bulk.hecos_codes.size).to eq(161)
        expect(bulk.hecos_codes).to include("100417", "101399")
      end

      it "counts labels that differ from Register's only in spacing" do
        expect(bulk.spacing_differences).to eq(3)
      end
    end

    it "takes the longest ITT subject the file name starts with" do
      physics = create(:allocation_subject, name: "Physics")
      physical_education = create(:allocation_subject, name: "Physical education")

      expect(form("HECoS Code\n100425\n", subject: nil, name: "Physics_-_relevant_degrees.csv").allocation_subject).to eq(physics)
      expect(form("HECoS Code\n100425\n", subject: nil, name: "Physical education.csv").allocation_subject).to eq(physical_education)
      expect(form("HECoS Code\n100425\n", subject: nil, name: "Physicsy.csv").allocation_subject).to be_nil
    end

    it "reads headers in any case, with a byte order mark, and only needs the HECoS code" do
      bulk = form("﻿hecos code,itt subject\n100417,chemistry\n\n,\n")

      expect(bulk).to be_valid
      expect(bulk.row_errors).to be_empty
      expect(bulk.hecos_codes).to eq(%w[100417])
    end

    it "accepts Register's CAH codes and labels" do
      expect(first_error("#{header}\n100417,Chemistry,CAH07-02-01,Chemistry,cah07-02,Chemistry,CAH07,Physical Sciences\n")).to be_nil
    end

    it "turns down rows that can't be used, numbered from the header row" do
      bulk = form(<<~CSV)
        HECoS Code,HECoS Label
        999999,quantum chemistry
        100417,chemistry
        ,chemistry
        100417,chemistry
      CSV

      expect(bulk).to be_valid
      expect(bulk.row_errors.map { |row| row.values_at(:line, :error) }).to eq([
        [2, "HECoS code not recognised"],
        [4, "Enter a HECoS code"],
        [5, "HECoS code is also on row 3"],
      ])
      expect(bulk.row_errors.first[:cells]).to include(hecos_code: "999999", hecos_label: "quantum chemistry")
    end

    it "checks the HECoS label" do
      expect(first_error("HECoS Code,HECoS Label\n100417,physics\n"))
        .to eq("HECoS Label “physics” doesn’t match HECoS code 100417, which is Chemistry")
    end

    it "checks Register's CAH codes and the CAH labels" do
      expect(first_error("HECoS Code,CAH2 Code\n100425,CAH07-02\n"))
        .to eq("CAH2 Code CAH07-02 doesn’t match HECoS code 100425, which is in Physics And Astronomy (CAH07-01)")
      expect(first_error("HECoS Code,CAH1 Label\n100425,engineering and technology\n"))
        .to eq("CAH1 Label “engineering and technology” doesn’t match HECoS code 100425, which is in Physical Sciences (CAH07)")
    end

    it "turns down a numeric CAH code used for a different category than on the other rows" do
      bulk = form(<<~CSV)
        HECoS Code,CAH2 Code
        100417,46060
        100413,46060
        100425,46060
      CSV

      expect(bulk.row_errors.map { |row| row.values_at(:line, :error) }).to eq([
        [4, "CAH2 Code 46060 is used for Chemistry (CAH07-02) on other rows, but HECoS code 100425 is in Physics And Astronomy (CAH07-01)"],
      ])
    end

    it "turns down a row for another ITT subject" do
      expect(first_error("HECoS Code,ITT subject\n100417,Biology\n"))
        .to eq("ITT subject is “Biology”, but this upload is for Chemistry")
    end

    describe "validation" do
      it "needs a year, an ITT subject and a file" do
        bulk = described_class.new
        expect(bulk).not_to be_valid
        expect(bulk.errors[:academic_year]).to include("Select an academic year")
        expect(bulk.errors[:allocation_subject_id]).to include("Select an ITT subject")
        expect(bulk.errors[:file]).to include("Select a CSV file to upload")
      end

      it "needs a HECoS Code column" do
        bulk = form("itt_subject,code\nChemistry,100417\n")
        expect(bulk).not_to be_valid
        expect(bulk.errors[:file]).to include("The CSV must have a HECoS Code column")
      end

      it "needs at least one row" do
        bulk = form("HECoS Code\n\n")
        expect(bulk).not_to be_valid
        expect(bulk.errors[:file]).to include("The CSV did not contain any relevant degrees")
      end

      it "turns down a file that isn't a CSV" do
        bulk = form("\"HECoS Code\n100417")
        expect(bulk).not_to be_valid
        expect(bulk.errors[:file]).to include("The selected file must be a CSV")
      end

      it "turns down a year that is live or has ended" do
        current = AcademicCycle.current || create(:academic_cycle, :current)
        bulk = described_class.new(academic_year: current.start_year, allocation_subject_id: chemistry.id,
                                   file: csv_file("HECoS Code\n100417\n"))
        expect(bulk).not_to be_valid
        expect(bulk.errors[:academic_year]).to include("You cannot change relevant degrees for a year that is live or has ended")
      end
    end
  end
end

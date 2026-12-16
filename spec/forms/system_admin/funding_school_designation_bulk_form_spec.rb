# frozen_string_literal: true

require "rails_helper"

module SystemAdmin
  describe FundingSchoolDesignationBulkForm do
    let(:cycle) { create(:academic_cycle, next_cycle: true) }
    let(:header) { "URN,Establishment Name,LA Name,Town,Region,Postcode,Establishment Status\n" }

    def upload(content, name: "schools.csv")
      Rack::Test::UploadedFile.new(StringIO.new(content), "text/csv", original_filename: name)
    end

    def form_for(content, **)
      described_class.new(academic_year: cycle.start_year, designation: "disadvantaged", file: upload(content, **))
    end

    def row(form, urn)
      form.rows.find { |r| r.urn == urn }
    end

    before do
      create(:school, urn: "100001", name: "Ashby Fields Primary School", town: "Leicester", postcode: "LE2 1AB")
      create(:school, urn: "100002", name: "St Mary's Church of England Primary School", town: "Ashford", postcode: "TN23 4PL")
      create(:school, urn: "100003", name: "Dene Valley School", town: "Sunderland", postcode: "SR4 7TP")
      create(:school, :closed, urn: "100004", name: "Fairway College", town: "Blackpool", postcode: "FY3 9HF")
    end

    it "reads the seven columns and checks each row" do
      form = form_for(header + <<~CSV)
        100001,Ashby Fields Primary School,Leicester,Leicester,East Midlands,LE2 1AB,Open
        100002,St Mary's C of E Primary School,Kent,Ashford,South East,TN23 4PL,"Open, but proposed to close"
        100003,Dene Valley School,Sunderland,Sunderland,North East,SR4 7TP,Closed
        100004,Fairway College,Blackpool,Blackpool,North West,FY3 9HF,Open
        999999,Harbour View Academy,Cornwall,Falmouth,South West,TR11 2SR,Open
        100001,Ashby Fields Primary School,Leicester,Leicester,East Midlands,LE2 1AB,Open
      CSV

      expect(form).to be_valid
      expect(form.header_row?).to be(true)
      expect(form.rows_to_add.map(&:urn)).to eq(%w[100001 100002 100003 100004 999999])
      closed_on = School.find_by(urn: "100004").close_date.to_fs(:govuk)
      expect(row(form, "100004").notes).to eq(["Closed in Register on #{closed_on}"])
      expect(row(form, "100003").notes).to eq(["The file gives the Establishment Status as Closed"])
      expect(row(form, "999999")).to have_attributes(new_school?: true, notes: ["Not in Register yet: the school will be added to Register from the file"])

      ashby = row(form, "100001")
      expect(ashby).to have_attributes(line: 2, la_name: "Leicester", region: "East Midlands", notes: [])

      expect(row(form, "100002").notes).to eq([
        "Establishment Status is “Open, but proposed to close”",
        "Register has the name “St Mary's Church of England Primary School”",
      ])

      reasons = form.rows_not_added.to_h { |r| [r.line, r.reason] }
      expect(reasons).to eq(
        7 => "URN is also on row 2",
      )
    end

    it "notes a town or postcode that differs from Register's, ignoring case and spacing" do
      form = form_for("#{header}100001,ashby fields primary school,Leicester,Leicester City,East Midlands,LE21AB,Open\n100003,,,,,SR4 7TQ,\n")

      expect(row(form, "100001").notes).to eq(["Register has the town “Leicester”"])
      expect(row(form, "100003").notes).to eq(["Register has the postcode “SR4 7TP”"])
    end

    it "notes an LA name or region that differs from Register's, and shows Register's when the file has none" do
      School.find_by(urn: "100001").update!(la_name: "Leicester", region: "East Midlands")
      form = form_for("#{header}100001,,Leicester City,,West Midlands,,\n100003,,,,,,\n")

      expect(row(form, "100001").notes).to eq(["Register has the region “East Midlands”", "Register has the LA name “Leicester”"])
      expect(row(form, "100003").shown(:la_name)).to be_nil
    end

    it "gives the LA name and region from the file for the schools to add" do
      form = form_for("#{header}100001,,Leicester,,East Midlands,,\n100003,,,,North East,,\n100002,,,,,,\n999999,,Cornwall,,South West,,\n")

      expect(JSON.parse(form.details_json)).to eq("100001" => { "la_name" => "Leicester", "region" => "East Midlands" }, "100003" => { "region" => "North East" })
    end

    it "gives every detail from the file for a school not in Register" do
      form = form_for("#{header}654321,New Academy,Leeds,Leeds,Yorkshire and the Humber,LS1 1AA,Open\n")

      expect(JSON.parse(form.details_json)).to eq(
        "654321" => {
          "name" => "New Academy", "la_name" => "Leeds", "town" => "Leeds", "region" => "Yorkshire and the Humber", "postcode" => "LS1 1AA",
          "comments" => "Added to Register from a CSV upload"
        },
      )
    end

    it "needs a name for a school not in Register, and notes a status other than Open" do
      form = form_for("#{header}654321,,,,,,\n765432,Shut School,,,,,Closed\n")

      expect(row(form, "654321").reason).to eq("URN 654321 isn’t in Register. Add its Establishment Name to the file so the school can be added.")
      expect(row(form, "765432").notes).to eq(["Not in Register yet: the school will be added to Register from the file", "The file gives the Establishment Status as Closed"])
    end

    it "checks an Academic year column against the year chosen" do
      next_label = "#{cycle.start_year + 1} to #{cycle.start_year + 2}"
      form = form_for(<<~CSV)
        Academic year,URN
        #{cycle.label},100001
        #{cycle.start_year}/#{(cycle.start_year + 1) % 100},100002
        #{next_label},100003
        next year,100004
        ,999999
      CSV

      expect(row(form, "100001").reason).to be_nil
      expect(row(form, "100002").reason).to be_nil
      expect(row(form, "100003").reason).to eq("Academic year is “#{next_label}”, but this upload is for #{cycle.label}")
      expect(row(form, "100004").reason).to eq("Academic year “next year” is not a year, such as #{cycle.label}")
      expect(row(form, "999999").reason).to start_with("URN 999999 isn’t in Register")
    end

    it "gives the notes and the file's Comments to save for each school" do
      form = form_for("#{header.chomp},Comments\n100001,Ashby Fields Primary School,,,,,,Checked with the LA\n100003,,,,,,Closed,\n654321,New Academy,,,,,,\n")

      expect(JSON.parse(form.details_json).transform_values { |details| details["comments"] }).to eq(
        "100001" => "Checked with the LA",
        "100003" => "The file gives the Establishment Status as Closed",
        "654321" => "Added to Register from a CSV upload",
      )
    end

    it "does not add a school already on the year's list" do
      create(:funding_school_designation, school: School.find_by(urn: "100001"), academic_cycle: cycle)
      form = form_for("#{header}100001,Ashby Fields Primary School,,,,,\n")

      expect(row(form, "100001").reason).to eq("Ashby Fields Primary School is already on the list for #{cycle.label}.")
    end

    it "reads GIAS headers in any order" do
      form = form_for("EstablishmentStatus (name),GOR (name),EstablishmentName,URN,LA (name)\nOpen,East Midlands,Ashby Fields Primary School,100001,Leicester\n")

      expect(form).to be_valid
      expect(row(form, "100001")).to have_attributes(region: "East Midlands", la_name: "Leicester", status: "Open", name: "Ashby Fields Primary School")
    end

    it "reads a file with one URN on each line and no header" do
      form = form_for("100001\n100003\n")

      expect(form).to be_valid
      expect(form.header_row?).to be(false)
      expect(form.rows.map(&:line)).to eq([1, 2])
      expect(form.rows.first.shown(:name)).to eq("Ashby Fields Primary School")
      expect(form.rows.first.shown(:region)).to be_nil
    end

    it "reads a Windows-1252 file" do
      form = form_for("#{header}100001,Ashby Fields Primary School – Annexe,,,,,\n".encode("Windows-1252"))

      expect(row(form, "100001").name).to eq("Ashby Fields Primary School – Annexe")
    end

    it "needs a URN column when there is a header row" do
      form = form_for("Establishment Name,Town\nAshby,Leicester\n")

      expect(form).not_to be_valid
      expect(form.errors[:file]).to eq(["The CSV must have a URN column"])
    end

    it "checks the file is there, is a CSV and has schools" do
      expect(described_class.new(academic_year: cycle.start_year, designation: "special").tap(&:valid?).errors[:file]).to eq(["Select a CSV file to upload"])
      expect(form_for("100001\n", name: "schools.xlsx").tap(&:valid?).errors[:file]).to eq(["The selected file must be a CSV"])
      expect(form_for(header).tap(&:valid?).errors[:file]).to eq(["The CSV did not contain any schools"])
    end

    it "limits the number of rows" do
      stub_const("#{described_class}::MAX_ROWS", 1)

      expect(form_for("100001\n100003\n").tap(&:valid?).errors[:file]).to eq(["The CSV must have 1 rows or fewer"])
    end

    it "checks the year and designation" do
      form = described_class.new(file: upload("100001\n"))

      expect(form).not_to be_valid
      expect(form.errors[:academic_year]).to eq(["Select an academic year"])
      expect(form.errors[:designation]).to eq(["Select whether the schools are disadvantaged or special"])
    end

    describe "#add!" do
      let(:user) { create(:user, :system_admin) }

      it "adds the schools for the URNs, checking each again" do
        create(:funding_school_designation, school: School.find_by(urn: "100003"), academic_cycle: cycle)
        form = described_class.new(academic_year: cycle.start_year, designation: "special", urns: "100001 100002 100003 100001", created_by: user)

        expect { expect(form.add!.map(&:urn)).to eq(%w[100001 100002]) }.to change(FundingSchoolDesignation, :count).by(2)
        expect(form.not_added).to eq(1)
        expect(FundingSchoolDesignation.last).to have_attributes(designation: "special", academic_cycle: cycle, created_by: user)
      end

      it "saves the file's LA name and region where Register has none" do
        School.find_by(urn: "100002").update!(la_name: "Kent")
        details = {
          "100001" => { "la_name" => "Leicester", "region" => "East Midlands" },
          "100002" => { "la_name" => "Medway", "region" => "South East", "name" => "Not used" },
          "100003" => "not a hash",
        }.to_json
        described_class.new(academic_year: cycle.start_year, designation: "special", urns: "100001 100002 100003", details: details).add!

        expect(School.find_by(urn: "100001")).to have_attributes(la_name: "Leicester", region: "East Midlands")
        expect(School.find_by(urn: "100002")).to have_attributes(la_name: "Kent", region: "South East", name: "St Mary's Church of England Primary School")
        expect(School.find_by(urn: "100003")).to have_attributes(la_name: nil, region: nil)
      end

      it "adds a school not in Register from the file's details" do
        details = {
          "654321" => { "name" => "New Academy", "la_name" => "Leeds", "town" => "Leeds", "region" => "Yorkshire and the Humber", "postcode" => "LS1 1AA" },
          "765432" => { "town" => "No name" },
        }.to_json
        form = described_class.new(academic_year: cycle.start_year, designation: "disadvantaged", urns: "654321 765432", details: details)

        expect { form.add! }.to change(School, :count).by(1).and change(FundingSchoolDesignation, :count).by(1)
        expect(School.find_by(urn: "654321")).to have_attributes(name: "New Academy", town: "Leeds", postcode: "LS1 1AA", la_name: "Leeds", region: "Yorkshire and the Humber")
        expect(form).to have_attributes(added_to_register: 1, not_added: 1)
      end

      it "saves each school's comments" do
        details = { "100001" => { "comments" => "Closed in Register on 1 May 2026; checked with the LA" } }.to_json
        described_class.new(academic_year: cycle.start_year, designation: "special", urns: "100001 100002", details: details).add!

        expect(FundingSchoolDesignation.joins(:school).pluck("schools.urn", :comments)).to contain_exactly(
          ["100001", "Closed in Register on 1 May 2026; checked with the LA"], ["100002", nil]
        )
      end

      it "ignores details that aren't JSON" do
        form = described_class.new(academic_year: cycle.start_year, designation: "special", urns: "100001", details: "{oops")

        expect(form.add!.map(&:urn)).to eq(%w[100001])
        expect(School.find_by(urn: "100001").la_name).to be_nil
      end

      it "adds nothing for a year that can no longer be changed" do
        current = AcademicCycle.current || create(:academic_cycle, :current)
        form = described_class.new(academic_year: current.start_year, designation: "special", urns: "100001")

        expect(form.add!).to be_nil
        expect(form.errors[:academic_year]).to eq(["You cannot add schools to a year that is live or has ended"])
      end

      it "adds nothing once the year has been sent for sign-off" do
        cycle.funding_publication_requests.create!(state: :awaiting_approval, submitted_by: user, submitted_at: Time.zone.now)
        form = described_class.new(academic_year: cycle.start_year, designation: "special", urns: "100001")

        expect { expect(form.add!).to be_nil }.not_to change(FundingSchoolDesignation, :count)
        expect(form.errors[:academic_year]).to eq(["You cannot add schools to a year that has been sent for sign-off"])
      end
    end
  end
end

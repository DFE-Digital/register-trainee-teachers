# frozen_string_literal: true

require "rails_helper"

feature "Relevant degree CAH management — ITT subject lists and bulk remove", feature_funding_management: true, feature_funding_management_edit: true do
  let(:user) { create(:user, :system_admin) }
  let(:future_cycle) { AcademicCycle.next }
  let(:current_cycle) { AcademicCycle.current }
  let!(:biology) { create(:allocation_subject, name: "Biology") }
  let!(:chemistry) { create(:allocation_subject, name: "Chemistry") }
  let(:chemistry_file) { Rails.root.join("spec/fixtures/files/relevant_degrees/Chemistry - relevant degrees.csv").to_s }
  let(:list_path) { "/system-admin/funding-management/relevant-degrees?academic_year=#{future_cycle.start_year}" }

  before { given_i_am_authenticated(user:) }

  def upload(path, subject: nil)
    visit list_path
    click_on "Upload an ITT subject list (CSV)"
    select future_cycle.label, from: "Which academic year is this for?"
    select subject, from: "Which ITT subject is this for?" if subject
    attach_file "Upload a CSV file", path
    click_on "Continue"
  end

  def csv_file(content, name: "upload.csv")
    dir = Dir.mktmpdir
    File.join(dir, name).tap { |path| File.write(path, content) }
  end

  def chemistry_codes = RelevantDegreeMapping.where(allocation_subject: chemistry).pluck(:hecos_code)

  scenario "uploads the Chemistry file, checks the changes and saves them" do
    upload(chemistry_file)

    expect(page).to have_css("h1", text: "Check the changes before saving")
    expect(page).to have_css(".govuk-summary-list", text: "Chemistry - relevant degrees.csv")
    within("#change-totals") do
      expect(page).to have_css("tr", text: "To add 161")
      expect(page).to have_css("tr", text: "To remove 0")
    end
    expect(page).to have_css(".govuk-inset-text", text: "3 labels in the file differ from Register’s only in spacing")
    expect(page).to have_css("#changes tbody tr", count: 161)
    expect(page).to have_css("#changes tr", text: "Add New 100417 Chemistry CAH07-02-01 Chemistry CAH07-02 Chemistry CAH07 Physical Sciences")
    expect(RelevantDegreeMapping.count).to eq(0)

    click_on "Save changes"

    expect(page).to have_css(".govuk-notification-banner--success", text: "Chemistry relevant degrees for #{future_cycle.label} saved: 161 added, 0 removed")
    expect(page).to have_select("ITT subject", selected: "Chemistry")
    expect(page).to have_text("161 relevant degrees for Chemistry: all 52 HECoS codes in Physical Sciences (CAH07) and all 109 in Engineering And Technology (CAH10).")
    expect(page).to have_css("#relevant-degrees tbody tr", count: 50)
    expect(page).to have_text("Showing 1 to 50 of 161 results")
    expect(chemistry_codes.size).to eq(161)
    expect(RelevantDegreeMapping.order(:reference_number).last.created_by).to eq(user)
  end

  scenario "a new file replaces the subject's list, keeping what hasn't changed" do
    kept = create(:relevant_degree_mapping, academic_cycle: future_cycle, allocation_subject: chemistry,
                                            cah_level_1_code: "CAH07", cah_level_2_code: "CAH07-02", hecos_code: "100417")
    create(:relevant_degree_mapping, academic_cycle: future_cycle, allocation_subject: chemistry,
                                     cah_level_1_code: "CAH10", cah_level_2_code: "CAH10-01", hecos_code: "100143")
    biology_degree = create(:relevant_degree_mapping, academic_cycle: future_cycle, allocation_subject: biology,
                                                      cah_level_1_code: "CAH10", cah_level_2_code: "CAH10-01", hecos_code: "100143")

    upload(csv_file("HECoS Code,HECoS Label\n100417,chemistry\n100413,analytical chemistry\n"), subject: "Chemistry")

    within("#change-totals") do
      expect(page).to have_css("tr", text: "To add 1")
      expect(page).to have_css("tr", text: "To remove 1")
      expect(page).to have_css("tr", text: "No change 1")
    end
    expect(page).to have_css(".govuk-warning-text", text: "1 HECoS code will be removed from Chemistry")
    expect(page.all("#changes tbody tr").map { |row| row.all("td").first(3).map(&:text) }).to eq([
      ["Remove", RelevantDegreeMapping.find_by(hecos_code: "100143", allocation_subject: chemistry).reference, "100143"],
      ["Add", "New", "100413"],
      ["No change", kept.reference, "100417"],
    ])

    click_on "Save changes"

    expect(page).to have_css(".govuk-notification-banner--success", text: "saved: 1 added, 1 removed")
    expect(chemistry_codes).to contain_exactly("100417", "100413")
    expect(kept.reload).to be_present
    expect(biology_degree.reload).to be_present
  end

  scenario "a file with problem rows is turned down whole" do
    content = File.read(chemistry_file).sub("100425,physics,36898,physics,46029", "100425,physics,36898,physics,46060")
    content += "999999,quantum chemistry,36929,chemistry,46060,chemistry,7,physical sciences\n"
    upload(csv_file(content, name: "Chemistry - relevant degrees.csv"))

    expect(page).to have_css("h1", text: "Fix the file and upload it again")
    expect(page).to have_css(".govuk-error-summary", text: "2 rows in the file need fixing. Nothing has been saved.")
    expect(page).to have_css("#rows-to-fix tr", text: "18 100425 physics 36898 physics 46060 physics and astronomy 7 physical sciences")
    expect(page).to have_css("#rows-to-fix tr", text: "CAH2 Code 46060 is used for Chemistry (CAH07-02) on other rows, but HECoS code 100425 is in Physics And Astronomy (CAH07-01)")
    expect(page).to have_css("#rows-to-fix tr", text: "163 999999 quantum chemistry")
    expect(page).to have_css("#rows-to-fix tr", text: "HECoS code not recognised")
    expect(RelevantDegreeMapping.count).to eq(0)
  end

  scenario "shows an error for a file without a HECoS Code column" do
    upload(csv_file("subject,code\nChemistry,100417\n"), subject: "Chemistry")

    expect(page).to have_css(".govuk-error-summary", text: "The CSV must have a HECoS Code column")
    expect(RelevantDegreeMapping.count).to eq(0)
  end

  scenario "offers a template with the list's columns" do
    visit "/system-admin/funding-management/relevant-degrees/bulk-upload"
    click_on "Download a template"

    expect(page.response_headers["Content-Type"]).to include("text/csv")
    rows = CSV.parse(page.body)
    expect(rows.first).to eq(["HECoS Code", "HECoS Label", "CAH3 Code", "CAH3 Label", "CAH2 Code", "CAH2 Label", "CAH1 Code", "CAH1 Label"])
    expect(rows.second).to eq(%w[100417 Chemistry CAH07-02-01 Chemistry CAH07-02 Chemistry CAH07] + ["Physical Sciences"])
  end

  context "with relevant degrees recorded" do
    let!(:chemistry_degree) do
      create(:relevant_degree_mapping, academic_cycle: future_cycle, allocation_subject: chemistry,
                                       cah_level_1_code: "CAH07", cah_level_2_code: "CAH07-02", hecos_code: "100417")
    end
    let!(:engineering_degree) do
      create(:relevant_degree_mapping, academic_cycle: future_cycle, allocation_subject: chemistry,
                                       cah_level_1_code: "CAH10", cah_level_2_code: "CAH10-01", hecos_code: "100143")
    end
    let!(:biology_degree) do
      create(:relevant_degree_mapping, academic_cycle: future_cycle, allocation_subject: biology,
                                       cah_level_1_code: "CAH03", cah_level_2_code: "CAH03-01", hecos_code: "100346")
    end

    scenario "lists every column and filters by ITT subject, CAH category and HECoS" do
      visit list_path

      expect(page.all("#relevant-degrees thead th").map(&:text).map(&:strip).drop(1)).to eq(
        ["ID", "ITT subject", "HECoS Code", "HECoS Label", "CAH3 Code", "CAH3 Label", "CAH2 Code", "CAH2 Label", "CAH1 Code", "CAH1 Label"],
      )
      expect(page).to have_css("#relevant-degrees tr", text: "#{chemistry_degree.reference} Chemistry 100417 Chemistry CAH07-02-01 Chemistry CAH07-02 Chemistry CAH07 Physical Sciences")
      expect(page).to have_css("#relevant-degrees tbody tr", count: 3)

      select "Chemistry", from: "ITT subject"
      click_on "Apply filters"
      expect(page).to have_css("#relevant-degrees tbody tr", count: 2)
      expect(page).to have_text("2 relevant degrees for Chemistry: 1 of 52 HECoS codes in Physical Sciences (CAH07) and 1 of 109 in Engineering And Technology (CAH10).")

      select "Engineering And Technology (CAH10)", from: "CAH level 1"
      click_on "Apply filters"
      expect(page).to have_css("#relevant-degrees tbody tr", count: 1)
      expect(page).to have_css("#relevant-degrees tr", text: engineering_degree.reference)

      visit "#{list_path}&q=analytical"
      expect(page).to have_text("No relevant degrees match these filters.")
      visit "#{list_path}&q=biology"
      expect(page).to have_css("#relevant-degrees tbody tr", count: 1)
      expect(page).to have_css("#relevant-degrees tr", text: biology_degree.reference)
    end

    scenario "downloads what the filters show in the upload's format" do
      visit "#{list_path}&itt_subject=#{chemistry.id}"
      click_on "Download these 2 (CSV)"

      expect(page.response_headers["Content-Disposition"]).to include("Chemistry - relevant degrees - #{future_cycle.label}.csv")
      rows = CSV.parse(page.body, headers: true)
      expect(rows.headers).to eq(["ID", "Academic year", "ITT subject", "HECoS Code", "HECoS Label", "CAH3 Code", "CAH3 Label", "CAH2 Code", "CAH2 Label", "CAH1 Code", "CAH1 Label"])
      expect(rows.map { |row| row["HECoS Code"] }).to eq(%w[100417 100143])
      expect(rows.first.to_h).to include("ID" => chemistry_degree.reference, "ITT subject" => "Chemistry", "CAH3 Code" => "CAH07-02-01", "CAH1 Label" => "Physical Sciences")
    end

    scenario "removes the selected relevant degrees after checking them, keeping the filters" do
      visit "#{list_path}&itt_subject=#{chemistry.id}"
      check "Select #{chemistry_degree.reference}, Chemistry, #{chemistry_degree.hecos_name}", allow_label_click: true
      check "Select #{engineering_degree.reference}, Chemistry, #{engineering_degree.hecos_name}", allow_label_click: true
      click_on "Remove selected"

      expect(page).to have_css("h1", text: "Are you sure you want to remove these 2 relevant degrees?")
      expect(page).to have_css("tbody tr", count: 2)
      expect(page).to have_css("tbody tr", text: "CAH10-01-09")
      click_on "Remove 2 relevant degrees"

      expect(page).to have_css(".govuk-notification-banner--success", text: "2 relevant degrees removed")
      expect(page).to have_select("ITT subject", selected: "Chemistry")
      expect(RelevantDegreeMapping.all).to contain_exactly(biology_degree)
    end

    scenario "asks for a selection when nothing is ticked" do
      visit list_path
      click_on "Remove selected"

      expect(page).to have_css(".govuk-notification-banner", text: "Select at least one relevant degree to remove.")
      expect(RelevantDegreeMapping.count).to eq(3)
    end

    scenario "Cancel keeps the selected relevant degrees" do
      visit list_path
      check "Select #{biology_degree.reference}, Biology, #{biology_degree.hecos_name}", allow_label_click: true
      click_on "Remove selected"
      expect(page).to have_css("h1", text: "Are you sure you want to remove this relevant degree?")
      click_on "Cancel"

      expect(page).to have_current_path(list_path)
      expect(RelevantDegreeMapping.count).to eq(3)
    end
  end

  scenario "a year that has gone live cannot be selected or removed" do
    live = create(:relevant_degree_mapping, academic_cycle: current_cycle, allocation_subject: biology)

    visit "/system-admin/funding-management/relevant-degrees?academic_year=#{current_cycle.start_year}"
    expect(page).to have_css("td", text: live.reference)
    expect(page).not_to have_field("Select #{live.reference}, Biology, #{live.hecos_name}")
    expect(page).not_to have_button("Remove selected")
    expect(page).not_to have_link("Upload an ITT subject list (CSV)")

    page.driver.submit :delete, "/system-admin/funding-management/relevant-degrees/remove", { mapping_ids: [live.id] }
    expect(page).to have_css(".govuk-notification-banner", text: "Select at least one relevant degree to remove.")
    expect(RelevantDegreeMapping.all).to contain_exactly(live)
  end
end

# frozen_string_literal: true

require "rails_helper"

feature "Funding schools management — bulk upload", feature_funding_management: true, feature_funding_management_edit: true do
  let(:user) { create(:user, :system_admin) }
  let(:future_cycle) { AcademicCycle.next }
  let(:upload_path) { "/system-admin/funding-management/schools/bulk-upload" }
  let(:csv) do
    <<~CSV
      URN,Establishment Name,LA Name,Town,Region,Postcode,Establishment Status
      137284,Ashby Fields Primary School,Leicester,Leicester,East Midlands,LE2 1AB,Open
      120001,St Mary's C of E Primary School,Kent,Ashford,South East,TN23 4PL,Open
      150477,Dene Valley School,Sunderland,Sunderland,North East,SR4 7TP,Closed
      104915,Elm Bank School,Coventry,Coventry,West Midlands,CV1 2DD,Open
      999998,Harbour View Academy,Cornwall,Falmouth,South West,TR11 2SR,Open
    CSV
  end

  before do
    given_i_am_authenticated(user:)
    create(:school, urn: "137284", name: "Ashby Fields Primary School", town: "Leicester", postcode: "LE2 1AB")
    create(:school, urn: "120001", name: "St Mary's Church of England Primary School", town: "Ashford", postcode: "TN23 4PL")
    create(:school, urn: "150477", name: "Dene Valley School", town: "Sunderland", postcode: "SR4 7TP")
    elm = create(:school, urn: "104915", name: "Elm Bank School", town: "Coventry", postcode: "CV1 2DD")
    create(:funding_school_designation, school: elm, academic_cycle: future_cycle, designation: :disadvantaged)
  end

  def when_i_upload(content, designation: "Disadvantaged school")
    file = Tempfile.new(["Disadvantaged schools", ".csv"])
    file.write(content)
    file.close
    visit upload_path
    select future_cycle.label, from: "Which academic year does this apply to?"
    choose designation
    attach_file "Upload a CSV file", file.path
    click_on "Upload and check"
  ensure
    file&.unlink
  end

  scenario "checks every row with the file's columns, then adds the schools that can be added" do
    when_i_upload(csv)

    expect(page).to have_css("h1", text: "Check the schools before adding them")
    expect(page).to have_css(".govuk-caption-l", text: "Disadvantaged schools, #{future_cycle.label}")
    within("#upload-totals") do
      expect(page).to have_css("tr", text: "To add 4")
      expect(page).to have_css("tr", text: "Of those, new to Register 1")
      expect(page).to have_css("tr", text: "Of those, with notes 2")
      expect(page).to have_css("tr", text: "Not added 1")
    end

    within("#rows-to-add") do
      expect(page).to have_css("th", text: "LA Name")
      expect(page).to have_css("th", text: "Region")
      expect(page).to have_css("th", text: "Establishment Status")
      expect(page).to have_css("tbody tr", text: "3 #{future_cycle.label} 120001 St Mary's C of E Primary School Open South East Kent Ashford TN23 4PL\nRegister has the name “St Mary's Church of England Primary School”")
      expect(page).to have_css("tbody tr", text: "2 #{future_cycle.label} 137284 Ashby Fields Primary School Open East Midlands Leicester Leicester LE2 1AB")
      expect(page).to have_css("tbody tr", text: "6 #{future_cycle.label} 999998 Harbour View Academy Open South West Cornwall Falmouth TR11 2SR\nNot in Register yet")
    end
    within("#rows-to-add") do
      expect(page).to have_css("tbody tr", text: "4 #{future_cycle.label} 150477 Dene Valley School Closed North East Sunderland Sunderland SR4 7TP\nThe file gives the Establishment Status as Closed")
    end
    within("#rows-not-added") do
      expect(page).to have_css("tbody tr", text: "Elm Bank School is already on the list for #{future_cycle.label}.")
    end
    expect(FundingSchoolDesignation.count).to eq(1)

    click_on "Add 4 schools"

    expect(page).to have_css(".govuk-notification-banner--success", text: "4 schools added to the #{future_cycle.label} disadvantaged school list, including 1 new to Register")
    expect(page).to have_current_path("/system-admin/funding-management/schools?academic_year=#{future_cycle.start_year}")
    expect(FundingSchoolDesignation.joins(:school).pluck("schools.urn")).to contain_exactly("104915", "137284", "120001", "150477", "999998")
    expect(FundingSchoolDesignation.joins(:school).find_by(schools: { urn: "150477" }).comments).to eq("The file gives the Establishment Status as Closed")
    expect(page).to have_css("tbody tr", text: "150477 Dene Valley School Disadvantaged school North East Sunderland Sunderland SR4 7TP The file gives the Establishment Status as Closed")
    expect(School.find_by(urn: "999998")).to have_attributes(name: "Harbour View Academy", town: "Falmouth", postcode: "TR11 2SR", la_name: "Cornwall", region: "South West")
    expect(School.find_by(urn: "137284")).to have_attributes(la_name: "Leicester", region: "East Midlands")
    expect(page).to have_css("tbody tr", text: "#{future_cycle.label} 137284 Ashby Fields Primary School Disadvantaged school East Midlands Leicester Leicester LE2 1AB")
  end

  scenario "tells you when a school changed between the check and adding" do
    when_i_upload(csv, designation: "Special school")
    create(:funding_school_designation, school: School.find_by(urn: "137284"), academic_cycle: future_cycle)

    click_on "Add 4 schools"

    expect(page).to have_text("3 schools added to the #{future_cycle.label} special school list, including 1 new to Register. 1 could not be added because it has changed since the check.")
  end

  scenario "shows nothing to add when no row can be added" do
    when_i_upload("URN\n999998\n104915\n")

    expect(page).to have_text("None of the schools in the file can be added.")
    expect(page).not_to have_button("Add 0 schools")
  end

  scenario "shows the problem with the file" do
    when_i_upload("Establishment Name,Town\nAshby,Leicester\n")

    expect(page).to have_css(".govuk-error-summary", text: "The CSV must have a URN column")
  end

  scenario "downloads a template with the columns" do
    visit upload_path
    click_on "Download a template"

    expect(page.response_headers["Content-Type"]).to include("text/csv")
    expect(page.body).to eq("Academic year,URN,Establishment Name,Establishment Status,Region,LA Name,Town,Postcode,Comments\n")
  end
end

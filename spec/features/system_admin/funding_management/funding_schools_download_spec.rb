# frozen_string_literal: true

require "rails_helper"

feature "Funding schools management — download", feature_funding_management: true do
  let(:user) { create(:user, :system_admin) }
  let(:future_cycle) { AcademicCycle.next }
  let(:current_cycle) { AcademicCycle.current }
  let(:header) { "Academic year,URN,Establishment Name,Designation,Establishment Status,Region,LA Name,Town,Postcode,Comments" }

  before do
    given_i_am_authenticated(user:)
    ashby = create(:school, urn: "137284", name: "Ashby Fields Primary School", town: "Leicester", postcode: "LE2 1AB", la_name: "Leicester", region: "East Midlands")
    brook = create(:school, :closed, urn: "141906", name: "=Brookside Academy", town: "Bradford", postcode: "BD7 1AB")
    create(:funding_school_designation, school: ashby, academic_cycle: future_cycle, designation: :disadvantaged)
    create(:funding_school_designation, school: brook, academic_cycle: future_cycle, designation: :special, comments: "Closed in Register on 1 May 2026")
    create(:funding_school_designation, school: create(:school, urn: "100001", name: "Cedar Academy"), academic_cycle: current_cycle)
  end

  scenario "downloads the year's list with the upload's columns" do
    visit "/system-admin/funding-management/schools?academic_year=#{future_cycle.start_year}"
    click_on "Download these 2 (CSV)"

    expect(page.response_headers["Content-Type"]).to include("text/csv")
    expect(page.response_headers["Content-Disposition"]).to include("Funding schools - #{future_cycle.label}.csv")
    expect(page.body.lines.map(&:chomp)).to eq([
      header,
      "#{future_cycle.label},141906,'=Brookside Academy,Special school,Closed,,,Bradford,BD7 1AB,Closed in Register on 1 May 2026",
      "#{future_cycle.label},137284,Ashby Fields Primary School,Disadvantaged school,Open,East Midlands,Leicester,Leicester,LE2 1AB,",
    ])
  end

  scenario "downloads every academic year" do
    visit "/system-admin/funding-management/schools?academic_year=all"
    click_on "Download these 3 (CSV)"

    expect(page.response_headers["Content-Disposition"]).to include("Funding schools - all academic years.csv")
    expect(page.body.lines.size).to eq(4)
    expect(page.body).to include("#{current_cycle.label},100001,Cedar Academy")
  end

  scenario "can be uploaded again" do
    visit "/system-admin/funding-management/schools/download?academic_year=#{future_cycle.start_year}"
    form = SystemAdmin::FundingSchoolDesignationBulkForm.new(
      academic_year: future_cycle.start_year, designation: "disadvantaged",
      file: Rack::Test::UploadedFile.new(StringIO.new(page.body), "text/csv", original_filename: "schools.csv")
    )

    expect(form).to be_valid
    expect(form.rows.map { |row| [row.urn, row.name, row.region, row.comments, row.reason] }).to eq([
      ["141906", "=Brookside Academy", "", "Closed in Register on 1 May 2026", "=Brookside Academy is already on the list for #{future_cycle.label}."],
      ["137284", "Ashby Fields Primary School", "East Midlands", "", "Ashby Fields Primary School is already on the list for #{future_cycle.label}."],
    ])
  end
end

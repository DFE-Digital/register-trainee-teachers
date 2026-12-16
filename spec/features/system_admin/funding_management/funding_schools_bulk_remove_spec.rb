# frozen_string_literal: true

require "rails_helper"

feature "Funding schools management — bulk remove", feature_funding_management: true, feature_funding_management_edit: true do
  let(:user) { create(:user, :system_admin) }
  let(:future_cycle) { AcademicCycle.next }
  let(:current_cycle) { AcademicCycle.current }
  let(:list_path) { "/system-admin/funding-management/schools?academic_year=#{future_cycle.start_year}" }

  let!(:ashby) { designation("100001", "Ashby Primary School") }
  let!(:brook) { designation("100002", "Brook Special School", designation: :special) }
  let!(:cedar) { designation("100003", "Cedar Academy") }

  before { given_i_am_authenticated(user:) }

  def designation(urn, name, designation: :disadvantaged, cycle: future_cycle)
    create(:funding_school_designation, school: create(:school, urn:, name:), academic_cycle: cycle, designation: designation)
  end

  def tick(record)
    check "Select #{record.school.name}, URN #{record.school.urn}, #{record.academic_cycle.label}", allow_label_click: true
  end

  scenario "removes the ticked schools after checking them" do
    visit list_path
    tick(ashby)
    tick(brook)
    click_on "Remove selected"

    expect(page).to have_css("h1", text: "Are you sure you want to remove these 2 schools?")
    expect(page).to have_css("tbody tr", count: 2)
    expect(page).to have_css("tbody tr", text: "100001 Ashby Primary School")
    expect(page).to have_css("tbody tr", text: "100002 Brook Special School")
    expect(page).to have_css("tbody tr", text: "Special school")
    click_on "Remove 2 schools"

    expect(page).to have_css(".govuk-notification-banner--success", text: "2 schools removed from the funding schools list")
    expect(page).to have_current_path(list_path)
    expect(FundingSchoolDesignation.all).to contain_exactly(cedar)
  end

  scenario "asks for a selection when nothing is ticked" do
    visit list_path
    click_on "Remove selected"

    expect(page).to have_css(".govuk-notification-banner", text: "Select at least one school to remove.")
    expect(FundingSchoolDesignation.count).to eq(3)
  end

  scenario "Cancel keeps the ticked school" do
    visit list_path
    tick(cedar)
    click_on "Remove selected"
    expect(page).to have_css("h1", text: "Are you sure you want to remove this school?")
    click_on "Cancel"

    expect(page).to have_current_path(list_path)
    expect(FundingSchoolDesignation.count).to eq(3)
  end

  scenario "each school can still be removed on its own" do
    visit list_path
    within("tr", text: "Cedar Academy") { click_on "Remove" }

    expect(page).to have_text("Cedar Academy removed from the funding schools list")
    expect(FundingSchoolDesignation.all).to contain_exactly(ashby, brook)
  end

  scenario "a year that has gone live cannot be ticked or removed" do
    live = designation("100004", "Live School", cycle: current_cycle)

    visit "/system-admin/funding-management/schools?academic_year=#{current_cycle.start_year}"
    expect(page).to have_css("td", text: "Live School")
    expect(page).not_to have_field("Select Live School, URN 100004, #{current_cycle.label}")
    expect(page).not_to have_button("Remove selected")

    page.driver.submit :delete, "/system-admin/funding-management/schools/remove", { designation_ids: [live.id] }
    expect(page).to have_css(".govuk-notification-banner", text: "Select at least one school to remove.")
    expect(FundingSchoolDesignation.where(id: live.id)).to exist
  end

  scenario "all academic years only offers the years that can change" do
    live = designation("100004", "Live School", cycle: current_cycle)

    visit "/system-admin/funding-management/schools?academic_year=all"
    expect(page).to have_field("Select Cedar Academy, URN 100003, #{future_cycle.label}", visible: :all)
    expect(page).not_to have_field("Select Live School, URN 100004, #{current_cycle.label}", visible: :all)

    tick(cedar)
    click_on "Remove selected"
    click_on "Remove 1 school"

    expect(page).to have_current_path("/system-admin/funding-management/schools?academic_year=all")
    expect(FundingSchoolDesignation.all).to contain_exactly(ashby, brook, live)
  end
end

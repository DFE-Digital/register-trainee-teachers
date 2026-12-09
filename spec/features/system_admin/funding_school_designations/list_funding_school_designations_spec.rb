# frozen_string_literal: true

require "rails_helper"

feature "List funding school designations" do
  let!(:current_cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let!(:previous_cycle) { academic_cycle_for(current_cycle.start_year - 1) }
  let!(:two_years_ago_cycle) { academic_cycle_for(current_cycle.start_year - 2) }
  let!(:three_years_ago_cycle) { academic_cycle_for(current_cycle.start_year - 3) }
  let!(:next_cycle) { academic_cycle_for(current_cycle.start_year + 1) }
  let!(:four_years_ago_cycle) { academic_cycle_for(current_cycle.start_year - 4) }

  def academic_cycle_for(start_year)
    AcademicCycle.for_year(start_year) || create(:academic_cycle, cycle_year: start_year)
  end

  context "as a system admin" do
    let(:user) { create(:user, :system_admin) }
    let!(:disadvantaged_school) { create(:school, name: "Greendale Primary", urn: "111111", town: "Greendale") }
    let!(:special_school) { create(:school, name: "Special Academy", urn: "222222", town: "Specialtown") }
    let!(:previous_year_school) { create(:school, name: "Previous Year School", urn: "333333") }
    let!(:four_years_ago_school) { create(:school, name: "Too Old School", urn: "444444") }

    before do
      create(:funding_school_designation, school: disadvantaged_school, academic_cycle: current_cycle)
      create(:funding_school_designation, :special, school: special_school, academic_cycle: current_cycle)
      create(:funding_school_designation, school: previous_year_school, academic_cycle: previous_cycle)
      create(:funding_school_designation, school: four_years_ago_school, academic_cycle: four_years_ago_cycle)

      given_i_am_authenticated(user:)
    end

    scenario "defaults to the current academic year" do
      when_i_visit_the_funding_school_designations_index_page
      then_i_see_the_current_schools
      and_i_do_not_see_schools_from_other_years
    end

    scenario "offers the current academic year, the three before it and the next one" do
      when_i_visit_the_funding_school_designations_index_page
      then_i_see_the_academic_year_options(
        next_cycle.label,
        current_cycle.label,
        previous_cycle.label,
        two_years_ago_cycle.label,
        three_years_ago_cycle.label,
      )
    end

    scenario "filters by academic year" do
      when_i_visit_the_funding_school_designations_index_page
      and_i_filter_by_academic_year(previous_cycle.label)
      then_i_see_the_previous_year_school
      and_i_do_not_see_the_current_schools
    end

    scenario "shows schools for all academic years" do
      when_i_visit_the_funding_school_designations_index_page
      and_i_filter_by_academic_year("All academic years")
      then_i_see_the_current_schools
      and_i_see_the_previous_year_school
      and_i_see_the_too_old_school
      and_i_see_the_academic_year_column
    end

    scenario "navigates from the funding tab" do
      when_i_visit_the_users_page
      and_i_click_funding
      and_i_click_disadvantaged_and_special_schools
      then_i_am_on_the_funding_school_designations_index_page
      and_the_funding_tab_is_highlighted
    end
  end

  context "as a non-system admin" do
    let(:user) { create(:user) }

    before do
      given_i_am_authenticated(user:)
    end

    scenario "cannot access the funding school designations index" do
      expect { when_i_visit_the_funding_school_designations_index_page }.to raise_error(ActionController::RoutingError)
    end
  end

  def when_i_visit_the_funding_school_designations_index_page
    funding_school_designations_index_page.load
  end

  def when_i_visit_the_users_page
    visit users_path
  end

  def and_i_click_funding
    click_link "Funding", exact: true
  end

  def and_i_click_disadvantaged_and_special_schools
    click_on "Disadvantaged and special schools"
  end

  def and_i_filter_by_academic_year(label)
    select label, from: "Academic year"
    click_on "Apply filter"
  end

  def and_the_funding_tab_is_highlighted
    expect(page).to have_css("a.app-tab-navigation__link[aria-current='page']", text: "Funding", exact_text: true)
  end

  def then_i_am_on_the_funding_school_designations_index_page
    expect(page).to have_current_path(funding_management_schools_path)
  end

  def then_i_see_the_academic_year_options(*labels)
    options = page.all("select#academic_year option").map { |option| option.text.strip }
    expect(options).to eq(["All academic years", *labels])
  end

  def then_i_see_the_current_schools
    expect(page).to have_css("h1", text: "Disadvantaged and special schools")
    expect(page).to have_text("Greendale Primary")
    expect(page).to have_text("111111")
    expect(page).to have_text("Greendale")
    expect(page).to have_text("Disadvantaged school")
    expect(page).to have_text("Special Academy")
    expect(page).to have_text("222222")
    expect(page).to have_text("Special school")
  end

  def and_i_do_not_see_the_current_schools
    expect(page).not_to have_text("Greendale Primary")
    expect(page).not_to have_text("Special Academy")
  end

  def then_i_see_the_previous_year_school
    expect(page).to have_text("Previous Year School")
    expect(page).to have_text("333333")
  end

  def and_i_see_the_previous_year_school
    then_i_see_the_previous_year_school
  end

  def and_i_see_the_too_old_school
    expect(page).to have_text("Too Old School")
  end

  def and_i_do_not_see_schools_from_other_years
    expect(page).not_to have_text("Previous Year School")
    expect(page).not_to have_text("Too Old School")
  end

  def and_i_see_the_academic_year_column
    expect(page).to have_css("th", text: "Academic year")
    expect(page).to have_text(current_cycle.label)
    expect(page).to have_text(previous_cycle.label)
  end
end

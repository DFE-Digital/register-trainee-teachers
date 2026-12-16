# frozen_string_literal: true

require "rails_helper"

feature "EYTDA placements are in settings, not schools", "feature_routes.early_years_teacher_degree_apprenticeship": true do
  background { given_i_am_authenticated }

  scenario "the placement pages and errors say setting" do
    given_two_schools_exist
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship)
    trainee.placements.destroy_all

    when_i_visit_the_new_placement_page
    then_i_see_the_setting_fields

    click_on "Continue"
    then_i_see_the_errors(
      "Select an existing setting or enter the details for a new setting",
      "Enter a setting name",
    )

    when_i_search_for("Acorn")
    then_i_see_the_setting_search_results

    click_on "Continue"
    then_i_see_the_errors("Select a placement setting")

    when_the_trainee_has_a_placement
    visit "/trainees/#{trainee.slug}/placements/confirm"
    then_the_placement_is_labelled_as_a_setting
  end

  scenario "other routes keep school or setting" do
    given_a_trainee_exists(:provider_led_postgrad)

    when_i_visit_the_new_placement_page
    expect(page).to have_text("Search for a school or setting by its unique reference number (URN), name or postcode")
    expect(page).to have_text("Placement school or setting is not listed")
    expect(page).to have_text("School or setting name")

    click_on "Continue"
    expect(page).to have_css(".govuk-error-summary", text: "Select an existing school or enter the details for a new school")
  end

private

  def given_two_schools_exist
    create(:school, name: "Little Acorns Nursery School", urn: "107823", town: "Leeds", postcode: "LS6 2AB")
    create(:school, name: "Acorn Primary School", urn: "107824", town: "Leeds", postcode: "LS6 3AB")
  end

  def when_i_visit_the_new_placement_page
    visit "/trainees/#{trainee.slug}/placements/new"
  end

  def then_i_see_the_setting_fields
    expect(page).to have_text("Search for a setting by its unique reference number (URN), name or postcode")
    expect(page).to have_text("Placement setting is not listed")
    expect(page).to have_text("Setting name")
    expect(page).to have_text("Setting unique reference number (URN) - if it has one")
    expect(page.find("main").text).not_to match(/school/i)
  end

  def then_i_see_the_errors(*messages)
    within(".govuk-error-summary") do
      messages.each { |message| expect(page).to have_text(message) }
      expect(page).not_to have_text(/school/i)
    end
  end

  def when_i_search_for(query)
    visit "/trainees/#{trainee.slug}/placements/new"
    fill_in "Search for a setting by its unique reference number (URN), name or postcode", with: query, visible: :all
    click_on "Continue"
  end

  def then_i_see_the_setting_search_results
    expect(page).to have_css(".govuk-caption-l", text: "Find setting")
    expect(page).to have_css("legend", text: "Setting")
    expect(page).to have_text("if the setting you’re looking for is not listed.")
    expect(page).not_to have_text("Find school")
  end

  def when_the_trainee_has_a_placement
    create(:placement, trainee: trainee, school: nil, name: "Little Acorns Day Nursery", urn: nil,
                       address: "14 Mill Lane\n\nOxford", postcode: "OX3 9DU")
  end

  def then_the_placement_is_labelled_as_a_setting
    expect(page).to have_css(".govuk-summary-list__key", text: "Setting")
    expect(page).not_to have_css(".govuk-summary-list__key", text: "School or setting")
  end
end

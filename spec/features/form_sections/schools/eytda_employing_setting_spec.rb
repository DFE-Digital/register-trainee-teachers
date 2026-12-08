# frozen_string_literal: true

require "rails_helper"

# The employing setting is on one page, as on the assessment only route: a
# search, or "Employing setting is not listed" to type it in with its address.
feature "early years teacher degree apprenticeship employing setting",
        "feature_routes.early_years_teacher_degree_apprenticeship": true do
  background { given_i_am_authenticated }

  let!(:nursery_school) { create(:school, name: "Little Acorns Nursery School", urn: "107823", town: "Leeds", postcode: "LS6 2AB") }

  scenario "there's no training partner: the section starts at the setting page" do
    given_an_eytda_trainee

    visit "/trainees/#{trainee.slug}/review-draft"
    expect(page).to have_link("Employing setting")
    expect(page).not_to have_text("Training partner")
    click_on "Employing setting"
    then_i_see_the_setting_page
  end

  scenario "the old pages go to the setting page" do
    given_an_eytda_trainee

    %w[training-partners/details/edit employing-schools/details/edit employing-setting/urn/edit employing-setting/details/edit].each do |page_path|
      visit "/trainees/#{trainee.slug}/#{page_path}"
      then_i_see_the_setting_page
    end
  end

  scenario "nothing entered asks for the setting, not a school" do
    given_an_eytda_trainee

    when_i_visit_the_setting_page
    click_on "Continue"
    within(".govuk-error-summary") do
      expect(page).to have_text("Enter the setting’s unique reference number (URN), name or postcode")
      expect(page).not_to have_text("school")
    end
  end

  scenario "a setting found in the search goes straight to Confirm" do
    given_an_eytda_trainee

    when_i_visit_the_setting_page
    fill_in "Search for a setting by its unique reference number (URN), name or postcode", with: "Acorns"
    click_on "Continue"

    expect(page).to have_css("legend", text: "Select the employing setting")
    expect(page).to have_field("Search for a setting by its unique reference number (URN), name or postcode", visible: :all)
    expect(page).not_to have_text("I cannot find the setting")
    choose "Little Acorns Nursery School"
    click_on "Continue"

    then_i_see_the_setting("Little Acorns Nursery School", "Leeds, LS6 2AB", "URN 107823")
    expect(trainee.reload).to have_attributes(employing_school: nursery_school, employing_school_name: nil, employing_school_not_applicable: false)
  end

  scenario "a setting that isn't listed is typed in with its address" do
    given_an_eytda_trainee

    when_i_visit_the_setting_page
    fill_in "Setting name", with: "Sunshine Day Nursery", visible: :all
    click_on "Continue"

    within(".govuk-error-summary") do
      expect(page).to have_text("Enter address line 1, typically the building and street")
      expect(page).to have_text("Enter town or city")
      expect(page).to have_text("Enter postcode")
    end
    expect(page).to have_css("details[open]", text: "Employing setting is not listed")

    fill_in "Setting unique reference number (URN) - if it has one", with: "EY123456"
    fill_in "Address line 1", with: "12 Mill Lane"
    fill_in "Town or city", with: "Harrogate"
    fill_in "Postcode", with: "HG1 4QT"
    click_on "Continue"

    then_i_see_the_setting("Sunshine Day Nursery", "12 Mill Lane, Harrogate, HG1 4QT", "URN EY123456")
    expect(trainee.reload).to have_attributes(employing_school_id: nil, employing_school_urn: "EY123456", employing_school_town: "Harrogate")
  end

  scenario "a setting without a URN" do
    given_an_eytda_trainee

    when_i_visit_the_setting_page
    when_i_type_in_a_setting
    then_i_see_the_setting("Sunshine Day Nursery", "12 Mill Lane, Harrogate, HG1 4QT", "No URN")
  end

  scenario "Change on the confirm page goes to the setting page, with the setting typed in" do
    given_an_eytda_trainee(employing_school_name: "Sunshine Day Nursery", employing_school_address_line_one: "12 Mill Lane",
                           employing_school_town: "Harrogate", employing_school_postcode: "HG1 4QT")

    visit "/trainees/#{trainee.slug}/schools/confirm"
    click_on "Change employing setting"
    then_i_see_the_setting_page
    expect(page).to have_css("details[open]", text: "Employing setting is not listed")
    expect(page).to have_field("Setting name", with: "Sunshine Day Nursery")
  end

  scenario "other routes still ask whether there's an employing school" do
    given_a_trainee_exists(:early_years_salaried, training_partner_not_applicable: true)

    visit "/trainees/#{trainee.slug}/employing-schools/details/edit"
    expect(page).to have_text("Is there an employing school?")
  end

private

  def given_an_eytda_trainee(**attributes)
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship, :draft, employing_school: nil, employing_school_name: nil, **attributes)
  end

  def when_i_visit_the_setting_page
    visit "/trainees/#{trainee.slug}/employing-schools/edit"
  end

  def then_i_see_the_setting_page
    expect(page).to have_current_path("/trainees/#{trainee.slug}/employing-schools/edit")
    expect(page).to have_css("h1", text: "What is the trainee’s employing setting?")
    expect(page).to have_text("Enter the early years setting or nursery where the trainee works.")
    expect(page).to have_text("Employing setting is not listed")
    expect(page).to have_text("Early years settings in England have a unique reference number (URN) if they are registered with Ofsted.")
    expect(page).not_to have_text("Does the employing setting have a URN?")
  end

  def when_i_type_in_a_setting
    fill_in "Setting name", with: "Sunshine Day Nursery", visible: :all
    fill_in "Address line 1", with: "12 Mill Lane", visible: :all
    fill_in "Town or city", with: "Harrogate", visible: :all
    fill_in "Postcode", with: "HG1 4QT", visible: :all
    click_on "Continue"
  end

  def then_i_see_the_setting(name, address, urn)
    expect(page).to have_current_path("/trainees/#{trainee.slug}/schools/confirm")
    expect(page).to have_css("h1", text: "Confirm employing setting")
    expect(page).not_to have_text("Training partner")
    row = page.find(".govuk-summary-list__row", text: "Employing setting")
    expect(row).to have_text(name)
    expect(row).to have_text(address)
    expect(row).to have_text(urn)
  end
end

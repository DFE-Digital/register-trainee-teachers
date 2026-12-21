# frozen_string_literal: true

require "rails_helper"

feature "Uploading an invalid funding file" do
  before do
    given_i_am_authenticated(user:)
    and_there_is_a_provider
    when_i_visit_the_provider_trainee_summary_upload_page
    then_i_am_on_the_provider_trainee_summary_upload_page
  end

  scenario "a file with blank required values" do
    when_i_upload("provider_trainee_summaries_with_blank_values.csv")
    then_i_see_the_errors(
      "Route is blank in row 4",
      "Cohort Level is blank in rows 3, 5",
    )
    and_no_funding_upload_is_created
  end

  scenario "a file with unrecognised column headings" do
    when_i_upload("invalid_provider_trainee_summaries.csv")
    then_i_see_the_errors(
      "The selected file has column headings that are not recognised: Provider thingy",
      "The selected file is missing the column headings: Provider",
    )
    and_no_funding_upload_is_created
  end

  scenario "a file with a provider that is not in Register" do
    when_i_upload("provider_trainee_summaries.csv")
    then_i_see_the_errors("Provider not found in Register: 2222")
    and_no_funding_upload_is_created
  end

private

  def user
    create(:user, :system_admin)
  end

  def and_there_is_a_provider
    create(:provider, accreditation_id: "1111")
  end

  def upload_page_url = "/system-admin/funding-uploads/new?funding_type=provider_trainee_summary"

  def when_i_visit_the_provider_trainee_summary_upload_page
    visit upload_page_url
  end

  def then_i_am_on_the_provider_trainee_summary_upload_page
    expect(page).to have_current_path(upload_page_url)
    expect(page).to have_text(t("components.page_titles.funding_uploads.new.provider_trainee_summary"))
  end

  def when_i_upload(fixture)
    select("January", from: "system_admin_funding_upload_form[month]")
    attach_file("system_admin_funding_upload_form[file]", Rails.root.join("spec/support/fixtures/#{fixture}"))
    click_on("Upload the file")
  end

  def then_i_see_the_errors(*messages)
    within(".govuk-error-summary") do
      messages.each { |message| expect(page).to have_text(message) }
    end
  end

  def and_no_funding_upload_is_created
    expect(SystemAdmin::FundingUpload.count).to eq(0)
  end
end

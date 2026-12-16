# frozen_string_literal: true

require "rails_helper"

feature "sign in account linked to different dsi page" do
  scenario "navigate to the page" do
    sign_in_account_linked_to_different_dsi_page.load

    expect(sign_in_account_linked_to_different_dsi_page.page_heading).to have_text(
      "Your Register account is linked to a different DfE Sign-in account",
    )
    expect(sign_in_account_linked_to_different_dsi_page).to have_text(
      "The email address from DfE Sign-in matches a Register account that is already linked to a different DfE Sign-in account.",
    )
    expect(sign_in_account_linked_to_different_dsi_page.main_content).to have_text(
      "becomingateacher@digital.education.gov.uk",
    )
    expect(sign_in_account_linked_to_different_dsi_page.home_button.text).to eq("Return home")
  end
end

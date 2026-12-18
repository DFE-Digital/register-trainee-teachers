# frozen_string_literal: true

require "rails_helper"

describe "A user authenticates via DfE Sign-in" do
  scenario "signing in successfully" do
    given_i_am_registered_as_a_user
    and_i_have_a_dfe_sign_in_account

    and_i_sign_in_via_dfe_sign_in

    then_i_am_redirected_to_the_root_path
    and_i_should_see_the_link_to_sign_out
    and_my_details_are_refreshed
  end

  scenario "visiting an authenticated path, redirect and signing in successfully, and being redirected to original path" do
    given_i_am_registered_as_a_user
    and_i_have_a_dfe_sign_in_account

    when_i_visit_the_trainees_page
    then_i_am_redirected_to_the_sign_in_path
    and_i_sign_in_via_dfe_sign_in

    then_i_am_redirected_back_to_the_trainee_page
    and_i_should_see_the_link_to_sign_out
    and_my_details_are_refreshed

    when_i_signed_in_more_than_2_hours_ago
    then_i_should_see_the_sign_in_page_again
  end

  scenario "first sign in with no uid stored" do
    given_i_am_registered_without_a_dfe_sign_in_uid
    and_i_sign_in_via_dfe_sign_in

    then_i_am_redirected_to_the_root_path
    and_my_dfe_sign_in_uid_is_stored
  end

  scenario "signing in by uid with a different email" do
    given_i_am_registered_as_a_user
    and_dsi_returns_the_same_uid_with_a_different_email
    and_i_sign_in_via_dfe_sign_in

    then_i_am_redirected_to_the_root_path
    and_my_email_is_updated
    and_my_dfe_sign_in_uid_is_unchanged
  end

  scenario "signing in with a different uid" do
    given_i_am_registered_as_a_user
    and_dsi_returns_a_different_uid
    and_i_sign_in_via_dfe_sign_in

    then_i_am_told_my_account_is_linked_to_a_different_dsi_account
    and_my_dfe_sign_in_uid_is_unchanged
  end

private

  def user
    @user ||= create(:user)
  end

  def given_i_am_registered_as_a_user
    user
  end

  def user_first_name
    "Bob"
  end

  def and_i_have_a_dfe_sign_in_account
    user.first_name = user_first_name
    user_exists_in_dfe_sign_in(user:)
  end

  def given_i_am_registered_without_a_dfe_sign_in_uid
    @user = create(:user, dfe_sign_in_uid: nil)
    @dfe_uid = SecureRandom.uuid
    user_exists_in_dfe_sign_in(
      user: build(
        :user,
        email: user.email,
        dfe_sign_in_uid: @dfe_uid,
        first_name: user.first_name,
        last_name: user.last_name,
      ),
    )
  end

  def and_dsi_returns_the_same_uid_with_a_different_email
    @original_uid = user.dfe_sign_in_uid
    @updated_email = "updated-#{user.email}"
    user_exists_in_dfe_sign_in(
      user: build(
        :user,
        email: @updated_email,
        dfe_sign_in_uid: @original_uid,
        first_name: user.first_name,
        last_name: user.last_name,
      ),
    )
  end

  def and_dsi_returns_a_different_uid
    @original_uid = user.dfe_sign_in_uid
    user_exists_in_dfe_sign_in(
      user: build(
        :user,
        email: user.email,
        dfe_sign_in_uid: SecureRandom.uuid,
        first_name: user.first_name,
        last_name: user.last_name,
      ),
    )
  end

  def when_i_visit_the_trainees_page
    trainee_index_page.load
  end

  def then_i_am_redirected_to_the_sign_in_path
    expect(sign_in_page).to be_displayed
  end

  def and_i_sign_in_via_dfe_sign_in
    visit_sign_in_page
  end

  def then_i_am_redirected_back_to_the_trainee_page
    expect(trainee_index_page).to be_displayed
  end

  def then_i_am_redirected_to_the_root_path
    expect(page).to have_current_path("/")
  end

  def and_i_should_see_the_link_to_sign_out
    expect(page).to have_text("Sign out")
  end

  def and_my_details_are_refreshed
    expect(user.reload.last_signed_in_at).not_to be_nil
    expect(user.reload.first_name).to eq(user_first_name)
  end

  def and_my_dfe_sign_in_uid_is_stored
    expect(user.reload.dfe_sign_in_uid).to eq(@dfe_uid)
  end

  def and_my_email_is_updated
    expect(user.reload.email).to eq(@updated_email)
  end

  def and_my_dfe_sign_in_uid_is_unchanged
    expect(user.reload.dfe_sign_in_uid).to eq(@original_uid)
  end

  def then_i_am_told_my_account_is_linked_to_a_different_dsi_account
    expect(sign_in_account_linked_to_different_dsi_page).to be_displayed
  end

  def then_i_should_see_the_sign_in_page_again
    expect(page).to have_button("Sign in using DfE Sign-in")
  end

  def when_i_signed_in_more_than_2_hours_ago
    Timecop.travel(2.hours.from_now + 1.second) do
      expect(trainee_index_page).to be_displayed
      trainee_index_page.load
    end
  end
end

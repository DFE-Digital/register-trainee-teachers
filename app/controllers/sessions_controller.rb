# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :authenticate

  def callback
    requested_path = session[:requested_path]
    reset_session

    DfESignInUser.begin_session!(session, request.env["omniauth.auth"])
    session[:requested_path] = requested_path.presence

    dfe_sign_in_user = DfESignInUser.load_from_session(session)
    register_user = dfe_sign_in_user&.user

    if register_user
      result = DfESignInUsers::Update.call(user: register_user, sign_in_user: dfe_sign_in_user)

      if result.linking_failed?
        clear_failed_sign_in
        redirect_to(sign_in_account_linked_to_different_dsi_path)
      else
        redirect_to(login_redirect_path)
      end
    elsif dfe_sign_in_user&.dfe_uid_mismatch?
      clear_failed_sign_in
      redirect_to(sign_in_account_linked_to_different_dsi_path)
    else
      clear_failed_sign_in
      redirect_to(sign_in_user_not_found_path)
    end
  end

  def signout
    reset_session

    redirect_to(root_path)
  end

private

  def clear_failed_sign_in
    session.delete(:requested_path)
    DfESignInUser.end_session!(session)
  end

  def login_redirect_path
    return organisations_path if current_user.multiple_organisations? || current_user.no_organisation?

    session.delete(:requested_path) || root_path
  end
end

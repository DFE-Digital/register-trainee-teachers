# frozen_string_literal: true

require "rails_helper"

describe SessionsController do
  include DfESignInUserHelper

  let(:user) { create(:user) }
  let(:request_callback) do
    request.env["omniauth.auth"] = user_exists_in_dfe_sign_in(user:)
    post :callback
  end

  describe "#callback" do
    context "existing database user" do
      it "creates a session for the signed in user" do
        request_callback
        expect(session[:dfe_sign_in_user]["dfe_sign_in_uid"]).to eq(user.dfe_sign_in_uid)
        expect(session[:dfe_sign_in_user]["email"]).to eq(user.email)

        expect(session[:dfe_sign_in_user]["first_name"]).to eq(user.first_name)
        expect(session[:dfe_sign_in_user]["last_name"]).to eq(user.last_name)
      end

      it "redirects to the trainees index page if no original path stored in the session" do
        request_callback
        expect(response).to redirect_to(root_path)
      end

      it "redirects to the original requested page if it exists in the session" do
        session[:requested_path] = "/trainees/awarded"
        request_callback
        expect(response).to redirect_to("/trainees/awarded")
      end

      it "clears the redirect_back_to key of the session after a redirect" do
        session[:requested_path] = "/trainees/awarded"
        request_callback
        expect(session[:requested_path]).to be_nil
      end
    end

    context "existing database user with no stored uid matched by email" do
      let(:user) { create(:user, dfe_sign_in_uid: nil) }
      let(:dfe_uid) { SecureRandom.uuid }
      let(:request_callback) do
        request.env["omniauth.auth"] = user_exists_in_dfe_sign_in(
          user: build(
            :user,
            email: user.email,
            dfe_sign_in_uid: dfe_uid,
            first_name: user.first_name,
            last_name: user.last_name,
          ),
        )
        post :callback
      end

      it "stores the dfe sign in uid and signs the user in" do
        request_callback

        expect(user.reload.dfe_sign_in_uid).to eq(dfe_uid)
        expect(response).to redirect_to(root_path)
      end
    end

    context "email matches a user with a different stored uid" do
      let(:user) { create(:user, dfe_sign_in_uid: SecureRandom.uuid) }
      let(:request_callback) do
        request.env["omniauth.auth"] = user_exists_in_dfe_sign_in(
          user: build(
            :user,
            email: user.email,
            dfe_sign_in_uid: SecureRandom.uuid,
            first_name: user.first_name,
            last_name: user.last_name,
          ),
        )
        post :callback
      end

      it "refuses the sign in" do
        request_callback

        expect(session[:dfe_sign_in_user]).to be_nil
        expect(user.reload.dfe_sign_in_uid).not_to be_nil
        expect(response).to redirect_to(sign_in_account_linked_to_different_dsi_path)
      end
    end

    context "non existing database user" do
      let(:user) { build(:user) }

      it "do not creates a session for the user" do
        request_callback
        expect(session[:dfe_sign_in_user]).to be_nil
      end

      it "deletes the requested_path session" do
        session[:requested_path] = "/trainees/awarded"
        request_callback
        expect(session[:requested_path]).to be_nil
      end

      it "redirects to the sign in user not found page" do
        request_callback
        expect(response).to redirect_to(sign_in_user_not_found_path)
      end
    end
  end
end

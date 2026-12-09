# frozen_string_literal: true

class SignInController < ApplicationController
  skip_before_action :authenticate

  def account_linked_to_different_dsi; end
end

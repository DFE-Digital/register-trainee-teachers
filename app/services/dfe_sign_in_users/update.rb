# frozen_string_literal: true

module DfESignInUsers
  class Update
    include ServicePattern

    attr_reader :user, :successful, :linking_failed

    alias_method :successful?, :successful
    alias_method :linking_failed?, :linking_failed

    def initialize(user:, sign_in_user:)
      @user = user
      @sign_in_user = sign_in_user
      @email_changed = email_changed?
      @was_unlinked = user.dfe_sign_in_uid.blank?
      @linking_failed = false

      attributes = {
        last_signed_in_at: Time.zone.now,
        email: sign_in_user.email,
      }

      attributes[:dfe_sign_in_uid] = sign_in_user.dfe_sign_in_uid if @was_unlinked
      attributes[:first_name] = sign_in_user.first_name if sign_in_user.first_name.present?
      attributes[:last_name] = sign_in_user.last_name if sign_in_user.last_name.present?

      @user.assign_attributes(attributes)
    end

    def call
      if save_profile
        @successful = true
        log_email_change if @email_changed
      else
        handle_failed_update
      end

      self
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      handle_failed_update
      self
    end

  private

    attr_reader :sign_in_user

    def save_profile
      user.valid? && user.save
    end

    def email_changed?
      return false if sign_in_user.email.blank?

      user.email.downcase != sign_in_user.email.downcase
    end

    def log_email_change
      Rails.logger.info("DSI sign-in: email updated for user_id=#{user.id}")
    end

    def handle_failed_update
      @successful = false
      reason = failure_reason
      Rails.logger.warn(
        "DSI sign-in: profile update failed for user_id=#{user.id} reason=#{reason}",
      )

      user.reload
      user.update_column(:last_signed_in_at, Time.zone.now)
      @linking_failed = @was_unlinked && user.dfe_sign_in_uid.blank?
    end

    def failure_reason
      if user.errors.any?
        user.errors.attribute_names.map(&:to_s).uniq.join(",")
      else
        "record_not_unique"
      end
    end
  end
end

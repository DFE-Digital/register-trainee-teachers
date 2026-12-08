# frozen_string_literal: true

module Trainees
  module TrainingPartners
    class DetailsController < BaseController
      before_action :employing_setting_route

      def edit
        @training_partner_form = Partners::TrainingPartnerForm.new(trainee)
      end

      def update
        @training_partner_form = Partners::TrainingPartnerForm.new(trainee, params: trainee_params, user: current_user)

        if @training_partner_form.stash_or_save!
          if @training_partner_form.training_partner_applicable?
            redirect_to(edit_trainee_training_partners_path(trainee))
          else
            redirect_to(step_wizard.next_step)
          end
        else
          render(:edit)
        end
      end

    private

      # The early years teacher degree apprenticeship has no training partner,
      # so its section starts at the employing setting.
      def employing_setting_route
        redirect_to(edit_trainee_employing_schools_path(trainee)) if trainee.requires_employing_setting?
      end

      def trainee_params
        params.expect(partners_training_partner_form: [:training_partner_not_applicable])
      end

      def step_wizard
        @step_wizard ||= Wizards::SchoolsStepWizard.new(trainee:, page_tracker:)
      end
    end
  end
end

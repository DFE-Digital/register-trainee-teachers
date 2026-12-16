# frozen_string_literal: true

module SystemAdmin
  # Answers a question left as "Policy clarification required" on a draft
  # funding record, so the year can be signed off. Gated by
  # funding_management_edit, and only while the year is a draft.
  class PolicyClarificationsController < ApplicationController
    before_action { require_feature_flag(:funding_management) }
    before_action { require_feature_flag(:funding_management_edit) }
    before_action :set_funding_method

    helper_method :academic_cycle

    def edit
      @form = PolicyClarificationAnswerForm.new(funding_method: @funding_method, question: params[:question])
    end

    def update
      @form = PolicyClarificationAnswerForm.new(funding_method: @funding_method, question: params[:question], answer: submitted_answer)
      references = @form.records.map(&:reference)

      if @form.save
        redirect_to(entry_path, flash: { success: "Policy clarification answered for #{references.to_sentence}" })
      else
        render(:edit)
      end
    end

  private

    attr_reader :academic_cycle

    def set_funding_method
      @academic_cycle = AcademicCycle.for_year(params[:academic_year].to_i)
      @funding_method = @academic_cycle&.funding_methods&.find_by(id: params[:id])
      return drafts_redirect(alert: "That funding record was not found.") if @funding_method.nil?

      # Nothing to answer, or the year can no longer change: back to the record.
      redirect_to(entry_path) unless editable_year? && @funding_method.policy_clarification_for(params[:question])
    end

    def editable_year?
      academic_cycle.draft? || academic_cycle.eytda_funding_draftable?
    end

    def drafts_redirect(flash_hash)
      redirect_to(funding_management_drafts_path, flash: flash_hash)
    end

    def entry_path
      funding_management_entry_path(@funding_method.id, academic_year: academic_cycle.start_year)
    end

    def submitted_answer
      params.fetch(PolicyClarificationAnswerForm.model_name.param_key, {}).permit(:answer)[:answer]
    end
  end
end

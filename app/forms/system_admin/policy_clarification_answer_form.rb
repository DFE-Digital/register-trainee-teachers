# frozen_string_literal: true

module SystemAdmin
  # Answers a question that was left as "Policy clarification required" when
  # funding was added. The answer goes on every record in the year with the
  # same open question and the same note: the records added together in Add
  # funding (one per route and amount).
  class PolicyClarificationAnswerForm
    include ActiveModel::Model

    ANSWERS = {
      "education_phase" => %w[primary secondary both],
      "student_finance" => %w[yes no],
    }.freeze

    ERRORS = {
      "education_phase" => "Select an education phase",
      "student_finance" => "Select whether student finance eligibility applies",
    }.freeze

    attr_accessor :funding_method, :question, :answer

    validate :answer_is_known

    def note = funding_method.policy_clarification_for(question)

    # The records this answer applies to, this one included.
    def records
      @records ||= funding_method.academic_cycle.funding_methods
        .where("funding_methods.policy_clarifications ->> :question = :note", question:, note:)
        .order(:reference_number)
        .to_a
    end

    def save
      return false unless valid?

      # Returns the records answered.
      FundingMethod.transaction do
        records.each do |record|
          record.update!(**stored_answer, policy_clarifications: record.policy_clarifications.except(question))
        end
      end
    end

  private

    def stored_answer
      case question
      when "education_phase" then { education_phase: answer }
      when "student_finance" then { student_finance_required: answer == "yes" }
      end
    end

    def answer_is_known
      errors.add(:answer, ERRORS.fetch(question)) unless ANSWERS.fetch(question).include?(answer.to_s)
    end
  end
end

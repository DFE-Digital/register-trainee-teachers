# frozen_string_literal: true

require "csv"

module Funding
  # The Funding requirements list as a CSV: every entry matching the page's
  # year and filters (not only the current page), in the same order as the
  # table, with every answer captured in Add funding. EYTDA amounts carried
  # forward from an earlier year are included and marked as such.
  class RequirementsExport
    # One column for each answer given in Add funding, in the order it asks
    # them, then the policy clarifications and when the record was added.
    HEADERS = [
      "Entry ID",
      "Academic year",
      "Status",
      "Funding type",
      "Funding method",
      "Training route",
      "Award type",
      "Education phase",
      "Financial Incentive criteria",
      "Subject",
      "Degree relevance",
      "School",
      "Training year",
      "Amount",
      "Available",
      "Student finance eligibility",
      "Eligible qualifications",
      "Policy clarification required",
      "Education phase: what needs clarifying",
      "Student finance eligibility: what needs clarifying",
      "Added on",
      "Last updated",
      "Source",
    ].freeze

    # Shown instead of an empty cell, so a reader can tell why there's no answer.
    NOT_ASKED = "Not asked"
    NOT_RECORDED = "Not recorded"

    # labels: an object with the SystemAdmin::FundingMethodsHelper label methods
    # (the controller's view helpers).
    def initialize(entries:, labels:, academic_cycle: nil, carried_forward_entries: [], carried_forward_source: nil)
      @entries = entries
      @labels = labels
      @academic_cycle = academic_cycle
      @carried_forward_entries = Array(carried_forward_entries)
      @carried_forward_source = carried_forward_source
    end

    def to_csv
      CSV.generate do |csv|
        csv << HEADERS
        entries.each { |row| csv << values_for(row, source: "This year") }
        carried_forward_entries.each { |row| csv << values_for(row, source: "Carried forward from #{carried_forward_source.label}") }
      end
    end

    def filename
      year = academic_cycle ? academic_cycle.label.parameterize : "all-academic-years"
      status = academic_cycle&.pre_release? ? "draft-" : ""

      "#{status}funding-requirements-#{year}-#{Time.zone.today.iso8601}.csv"
    end

  private

    attr_reader :entries, :labels, :academic_cycle, :carried_forward_entries, :carried_forward_source

    def values_for(row, source:)
      not_available = row[:availability].to_s == "not_available"
      clarifications = row[:policy_clarifications] || {}

      [
        row[:entry_id],
        row[:academic_year],
        status_for(row[:academic_year_start]),
        labels.funding_type_label(row[:funding_type]),
        labels.funding_method_cell(row[:funding_method], row[:funding_type], row[:training_route]),
        labels.route_enum_name(row[:training_route]),
        TRAINING_ROUTE_AWARD_TYPE[row[:training_route].to_s.to_sym],
        education_phase_for(row, clarifications),
        financial_incentive_for(row),
        row[:subject],
        labels.degree_relevance_label(row[:degree_relevance]),
        labels.school_disadvantage_label(row[:school_disadvantage]),
        labels.training_year_label(row[:training_year], row[:academic_year_start]),
        not_available ? nil : row[:amount],
        not_available ? "No" : "Yes",
        student_finance_for(row, clarifications),
        labels.eligible_qualification_labels(row[:eligible_qualifications]).join("; ").presence || NOT_ASKED,
        clarifications.any? ? "Yes" : "No",
        clarifications["education_phase"],
        clarifications["student_finance"],
        row[:created_at]&.to_date&.iso8601,
        row[:updated_at]&.to_date&.iso8601,
        source,
      ].map { |value| CsvValueSanitiser.new(value).sanitise }
    end

    # Records added before education phase was saved have none.
    def education_phase_for(row, clarifications)
      return labels.education_phase_label(FundingMethod::POLICY_CLARIFICATION) if clarifications.key?("education_phase")

      labels.education_phase_label(row[:education_phase]) || NOT_RECORDED
    end

    # Student finance isn't asked for grants or the Early years tiered bursary.
    def student_finance_for(row, clarifications)
      return labels.student_finance_required_label(FundingMethod::POLICY_CLARIFICATION) if clarifications.key?("student_finance")

      labels.student_finance_required_label(row[:student_finance_required]) || NOT_ASKED
    end

    # The Financial Incentive criterion the record was split on, if any.
    def financial_incentive_for(row)
      criterion =
        if row[:degree_relevance].present? then ::Funding::AmountMatrix::DEGREE_RELEVANCY
        elsif row[:school_disadvantage].present? then ::Funding::AmountMatrix::DISADVANTAGED_SPECIAL
        else ::Funding::AmountMatrix::NEITHER
        end
      ::Funding::AmountMatrix.incentive_label(criterion)
    end

    def status_for(start_year)
      cycle = cycles_by_start_year[start_year]
      cycle && labels.academic_year_status_label(cycle)
    end

    def cycles_by_start_year
      @cycles_by_start_year ||= begin
        years = (entries + carried_forward_entries).map { |row| row[:academic_year_start] }.uniq
        AcademicCycle.all.select { |cycle| years.include?(cycle.start_year) }.index_by(&:start_year)
      end
    end
  end
end

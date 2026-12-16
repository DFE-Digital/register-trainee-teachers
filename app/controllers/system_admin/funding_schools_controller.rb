# frozen_string_literal: true

require "csv"

module SystemAdmin
  # Funding schools management — record which schools are disadvantaged / special
  # schools for funding purposes, per academic year. Part of the Funding
  # management area; reads gated by funding_management, writes by
  # funding_management_edit. Schools can be added one at a time or from a CSV
  # (checked on a page before they are added), and removed one at a time, or
  # ticked and removed together after a check page. The list downloads as a CSV
  # with the upload's columns, so it can be changed and uploaded again.
  class FundingSchoolsController < ApplicationController
    WRITE_ACTIONS = %i[start show update check save bulk_new bulk_create bulk_save bulk_template destroy confirm_bulk_destroy bulk_destroy].freeze
    DRAFT_KEY = "funding_school_draft"
    # The upload's columns, with the designation after the school's name.
    DOWNLOAD_COLUMNS = [
      "Academic year", "URN", "Establishment Name", "Designation", "Establishment Status", "Region", "LA Name", "Town", "Postcode", "Comments"
    ].freeze
    # "Add a school" asks one question per page, then shows the school's details.
    STEPS = %w[academic_year designation school].freeze
    STEP_FIELDS = {
      "academic_year" => %i[academic_year],
      "designation" => %i[designation],
      "school" => %i[school_id school_search],
    }.freeze

    before_action { require_feature_flag(:funding_management) }
    before_action -> { require_feature_flag(:funding_management_edit) }, only: WRITE_ACTIONS
    before_action :set_academic_cycle, only: %i[index download]
    before_action :set_step, only: %i[show update]

    helper_method :academic_cycle, :all_years?, :can_manage_schools?, :draft, :editing?, :previous_step

    def index
      @designations = listed_designations
    end

    # The list as shown, as a CSV.
    def download
      csv = CSV.generate do |rows|
        rows << DOWNLOAD_COLUMNS
        listed_designations.each { |designation| rows << download_row(designation) }
      end
      send_data(csv, filename: "Funding schools - #{all_years? ? 'all academic years' : academic_cycle&.label}.csv", type: "text/csv")
    end

    # Start "Add a school". Keeps a year only when starting from that year's list.
    def start
      session[DRAFT_KEY] = { "academic_year" => params[:academic_year].presence }.compact
      redirect_to(funding_management_school_step_path(step: STEPS.first))
    end

    def show
      @step_form = FundingSchoolDesignationStepForm.new(draft.slice("academic_year", "designation", "school_id", "school_search").merge(step: @step))
      render(step_template)
    end

    def update
      @step_form = FundingSchoolDesignationStepForm.new(draft_answers.merge(submitted_params).merge(step: @step))

      if @step_form.valid?
        answers = submitted_params
        if @step == "school"
          # Keep the resolved school, so the check page shows its details.
          answers = { "school_id" => @step_form.school.id.to_s, "school_search" => @step_form.school.name }
        end
        session[DRAFT_KEY] = draft.merge(answers)
        redirect_to(next_screen_path)
      else
        render(step_template)
      end
    end

    # Check the school's details before adding it.
    def check
      redirect_to(funding_management_new_school_path) and return if draft.slice("academic_year", "designation", "school_id").size < 3

      @form = draft_form
      @form.valid? # shows any problem, such as the school being added since
    end

    def save
      @form = draft_form
      @form.created_by = audit_user
      if @form.save!
        session.delete(DRAFT_KEY)
        redirect_to(
          funding_management_schools_path(academic_year: @form.academic_year),
          flash: { success: "#{@form.school.name} added to the funding schools list" },
        )
      else
        render(:check)
      end
    end

    # CSV bulk upload: choose the year, designation and file, check every row,
    # then add the schools that can be added.
    def bulk_new
      @form = FundingSchoolDesignationBulkForm.new(academic_year: params[:academic_year].presence || default_year)
    end

    # Checks the file and shows what would be added. Saves nothing.
    def bulk_create
      @form = FundingSchoolDesignationBulkForm.new(bulk_params)
      render(@form.valid? ? :bulk_check : :bulk_new)
    end

    def bulk_save
      form = FundingSchoolDesignationBulkForm.new(bulk_save_params.merge(created_by: audit_user))
      unless form.add!
        return redirect_to(funding_management_bulk_new_schools_path(academic_year: form.academic_year), flash: { alert: form.errors.messages.values.flatten.first })
      end

      redirect_to(funding_management_schools_path(academic_year: form.academic_year), flash: { success: bulk_saved_message(form) })
    end

    def bulk_template
      send_data(
        CSV.generate_line(FundingSchoolDesignationBulkForm::COLUMNS.values),
        filename: "funding schools upload template.csv",
        type: "text/csv",
      )
    end

    def destroy
      designation = FundingSchoolDesignation.find(params.expect(:id))
      year = designation.academic_cycle.start_year
      name = designation.school.name

      unless can_manage_schools?(designation.academic_cycle)
        redirect_to(funding_management_schools_path(academic_year: year),
                    flash: { alert: t(".locked") })
        return
      end

      designation.destroy!
      redirect_to(funding_management_schools_path(academic_year: year),
                  flash: { success: "#{name} removed from the funding schools list" })
    end

    # Bulk remove: check the ticked schools, then remove them.
    def confirm_bulk_destroy
      @designations = selected_designations
      return if @designations.any?

      index_redirect(alert: "Select at least one school to remove.")
    end

    def bulk_destroy
      designations = selected_designations
      return index_redirect(alert: "Select at least one school to remove.") if designations.empty?

      count = designations.size
      FundingSchoolDesignation.where(id: designations.map(&:id)).destroy_all
      index_redirect(success: "#{count} #{'school'.pluralize(count)} removed from the funding schools list")
    end

  private

    def listed_designations
      scope = FundingSchoolDesignation.includes(:school, :academic_cycle).joins(:school)
      scope = scope.where(academic_cycle:) unless all_years?
      scope.order("schools.name")
    end

    def download_row(designation)
      school = designation.school
      [
        designation.academic_cycle.label, school.urn, school.name, designation.designation_label,
        school.close_date ? "Closed" : "Open", school.region, school.la_name, school.town, school.postcode, designation.comments
      ].map { |value| csv_safe(value) }
    end

    # Stops a spreadsheet reading a value such as "=SUM(A1)" as a formula.
    def csv_safe(value)
      CsvValueSanitiser.new(value).safe? ? value : "'#{value}"
    end

    # The ticked schools whose year can still be changed, by year and name.
    def selected_designations
      ids = Array(params[:designation_ids]).compact_blank
      FundingSchoolDesignation.where(id: ids).includes(:school, :academic_cycle)
        .select { |designation| can_manage_schools?(designation.academic_cycle) }
        .sort_by { |designation| [designation.academic_cycle.start_year, designation.school.name] }
    end

    # Back to the list, for the year it was showing.
    def index_redirect(flash_hash)
      redirect_to(funding_management_schools_path(academic_year: params[:academic_year].presence), flash: flash_hash)
    end

    def all_years?
      params[:academic_year].to_s == "all"
    end

    def set_academic_cycle
      return if all_years?

      year = params[:academic_year].presence&.to_i
      # Default to the nearest editable (future) year — the one you'd manage —
      # rather than the current live year, whose list is already locked.
      @academic_cycle = (AcademicCycle.for_year(year) if year) ||
        helpers.addable_cycles.min_by(&:start_year) ||
        AcademicCycle.current
    end

    attr_reader :academic_cycle

    # Whether schools can still be managed for a cycle. Mirrors funding
    # requirements exactly: editable only while the year is a draft — once
    # submitted for approval or published, the school list is locked and is
    # approved/released together with the funding for that year.
    def can_manage_schools?(cycle)
      # Asked for every row of the list, so worked out once a year.
      @can_manage_schools ||= {}
      return @can_manage_schools[cycle&.id] if @can_manage_schools.key?(cycle&.id)

      @can_manage_schools[cycle&.id] = helpers.funding_year_editable?(cycle)
    end

    def default_year
      helpers.addable_cycles.first&.start_year
    end

    def draft
      session[DRAFT_KEY] ||= {}
    end

    def draft_answers
      draft.slice("academic_year", "designation")
    end

    def set_step
      @step = params[:step]
      redirect_to(funding_management_new_school_path) unless STEPS.include?(@step)
    end

    def step_template
      "system_admin/funding_schools/steps/#{@step}"
    end

    def editing?
      params[:from] == "check"
    end

    def submitted_params
      params.fetch(:funding_school_designation_step_form, {}).permit(*STEP_FIELDS.fetch(@step, [])).to_h
    end

    def next_screen_path
      next_step = STEPS[STEPS.index(@step) + 1]
      return funding_management_school_check_path if editing? || next_step.nil?

      funding_management_school_step_path(step: next_step)
    end

    def previous_step
      index = STEPS.index(@step)
      STEPS[index - 1] if index&.positive?
    end

    # The saved answers as the designation form (which runs every rule again).
    def draft_form
      urn = School.find_by(id: draft["school_id"])&.urn
      FundingSchoolDesignationForm.new(academic_year: draft["academic_year"], designation: draft["designation"], urn: urn)
    end

    def bulk_params
      params.fetch(:funding_school_designation_bulk_form, {}).permit(:academic_year, :designation, :file)
    end

    def bulk_save_params
      { academic_year: params[:academic_year], designation: params[:designation], urns: params[:urns].to_s, details: params[:details].to_s }
    end

    def bulk_saved_message(form)
      added = form.added.size
      message = "#{added} #{'school'.pluralize(added)} added to the #{form.academic_cycle.label} #{form.designation_label.downcase} list"
      message = "#{message}, including #{form.added_to_register} new to Register" if form.added_to_register.positive?
      return message if form.not_added.zero?

      "#{message}. #{form.not_added} could not be added because #{form.not_added == 1 ? 'it has' : 'they have'} changed since the check."
    end
  end
end

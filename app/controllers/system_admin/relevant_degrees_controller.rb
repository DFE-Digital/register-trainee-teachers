# frozen_string_literal: true

require "csv"

module SystemAdmin
  # Relevant degree CAH management — define, per academic year and ITT subject,
  # the degrees (HECoS codes under a CAH level 2) that count as a relevant degree
  # for funding. A multi-page add wizard, one question per page (academic year →
  # ITT subject → CAH level 1 → CAH level 2 → HECoS → check answers), with a
  # session-backed draft. CAH level 2 is skipped when the level 1 category has a
  # single level 2, which the wizard then sets. Management only (no evaluation
  # wiring yet). Reads gated by funding_management, writes by
  # funding_management_edit.
  #
  # The list shows each relevant degree with its HECoS code and CAH level 3, 2
  # and 1 code and label, filtered and paged, and downloads as CSV. An ITT
  # subject's whole list can be replaced from a CSV in the same format, after a
  # check page.
  class RelevantDegreesController < ApplicationController
    DRAFT_KEY = "relevant_degree_draft"
    STEPS = %w[academic_year subject cah_level_1 cah_level_2 hecos].freeze
    STEP_FIELDS = {
      "academic_year" => %i[academic_year],
      "subject" => %i[allocation_subject_id],
      "cah_level_1" => %i[cah_level_1_code],
      "cah_level_2" => %i[cah_level_2_code],
      "hecos" => [{ hecos_codes: [] }],
    }.freeze
    # Steps that asked two questions at once, before the one-question-per-page split.
    LEGACY_STEPS = { "year_subject" => "academic_year", "cah_levels" => "cah_level_1" }.freeze
    WRITE_ACTIONS = %i[start show update check create bulk_new bulk_create bulk_check bulk_save bulk_template confirm_bulk_destroy bulk_destroy].freeze
    UPLOAD_KEY = "relevant_degree_upload"
    PER_PAGE = 50
    FILTER_KEYS = %i[academic_year itt_subject cah_level_1 cah_level_2 q].freeze
    HIERARCHY_COLUMNS = ::Funding::CahReference::HIERARCHY_COLUMNS
    # A checked upload waiting to be saved.
    PendingUpload = Data.define(:academic_cycle, :allocation_subject, :file_name, :hecos_codes, :row_count, :spacing_differences)

    before_action { require_feature_flag(:funding_management) }
    before_action -> { require_feature_flag(:funding_management_edit) }, only: WRITE_ACTIONS
    before_action :set_step, only: %i[show update]
    before_action :set_academic_cycle, only: %i[index download]

    helper_method :academic_cycle, :all_years?, :can_manage_relevant_degrees?, :draft,
                  :wizard_previous_step, :editing?, :cah_level_2_automatic?, :filter_params, :filter_subject,
                  :level_1_filter_options, :level_2_filter_options

    def index
      @filtered_mappings = filtered_mappings
      @mappings = Kaminari.paginate_array(@filtered_mappings).page(params[:page]).per(PER_PAGE)
    end

    # The filtered list as CSV, with the columns an upload reads.
    def download
      csv = CSV.generate do |rows|
        rows << ["ID", "Academic year", "ITT subject", *HIERARCHY_COLUMNS.keys]
        filtered_mappings.each do |mapping|
          rows << [mapping.reference, mapping.academic_cycle.label, mapping.allocation_subject.name,
                   *mapping.hierarchy.values_at(*HIERARCHY_COLUMNS.values)]
        end
      end
      send_data(csv, filename: download_file_name, type: "text/csv")
    end

    def start
      # Only keep a year the user has already chosen (by starting from that year's
      # page); otherwise nothing is preselected.
      seed = { "academic_year" => params[:academic_year].presence }.compact
      session[DRAFT_KEY] = seed
      redirect_to(funding_management_relevant_degree_step_path(step: STEPS.first))
    end

    def show
      # A page that does not apply (CAH level 2 with a single option) moves on.
      redirect_to(next_screen_path) and return unless applicable_step?(@step)

      @step_form = step_form_from_draft
      render(step_template)
    end

    def create
      @form = build_form
      @form.created_by = audit_user

      if @form.save!
        subject = AllocationSubject.find_by(id: @form.allocation_subject_id)
        year = @form.academic_year
        count = @form.created_mappings.size
        references = @form.created_mappings.map(&:reference)
        reset_draft
        redirect_to(
          funding_management_relevant_degrees_path(academic_year: year),
          flash: { success: "#{count} relevant degree #{'record'.pluralize(count)} added for #{subject&.name} (#{references.first}–#{references.last})" },
        )
      else
        render(:check)
      end
    end

    def update
      submitted = submitted_params
      @step_form = step_form(submitted)

      if @step_form.valid?
        level_1_changed = @step == "cah_level_1" && submitted[:cah_level_1_code] != draft["cah_level_1_code"]
        merge_into_draft(submitted)
        apply_cah_level_1_change if level_1_changed
        # A new level 1 needs its level 2 and HECoS codes answering again, so walk
        # the pages rather than returning straight to Check answers.
        redirect_to(next_screen_path(editing: editing? && !level_1_changed))
      else
        render(step_template)
      end
    end

    def check
      redirect_to(funding_management_new_relevant_degree_path) and return if draft["academic_year"].blank?

      @form = build_form
    end

    # CSV upload: one ITT subject's full list of relevant degrees for a year.
    def bulk_new
      @form = RelevantDegreeBulkForm.new(
        academic_year: params[:academic_year].presence || helpers.addable_cycles.min_by(&:start_year)&.start_year,
        allocation_subject_id: params[:itt_subject].presence,
      )
    end

    def bulk_create
      @form = RelevantDegreeBulkForm.new(bulk_params)

      if !@form.valid?
        render(:bulk_new)
      elsif @form.row_errors.any?
        render(:bulk_errors)
      else
        session[UPLOAD_KEY] = {
          "academic_year" => @form.academic_cycle.start_year, "allocation_subject_id" => @form.allocation_subject.id,
          "file_name" => @form.file_name, "hecos_codes" => @form.hecos_codes,
          "row_count" => @form.rows.size, "spacing_differences" => @form.spacing_differences
        }
        redirect_to(funding_management_bulk_check_relevant_degrees_path)
      end
    end

    # What saving the uploaded file would add, remove and keep.
    def bulk_check
      @upload = pending_upload
      return redirect_to(funding_management_bulk_new_relevant_degrees_path) if @upload.nil?

      @change = list_change(@upload)
    end

    def bulk_save
      upload = pending_upload
      return redirect_to(funding_management_bulk_new_relevant_degrees_path) if upload.nil?

      filters = { academic_year: upload.academic_cycle.start_year, itt_subject: upload.allocation_subject.id }
      return index_redirect(filters, alert: "Relevant degrees for #{upload.academic_cycle.label} can no longer be changed.") unless can_manage_relevant_degrees?(upload.academic_cycle)

      counts = list_change(upload).apply!(created_by: audit_user)
      session.delete(UPLOAD_KEY)
      index_redirect(filters, success: "#{upload.allocation_subject.name} relevant degrees for #{upload.academic_cycle.label} saved: #{counts[:added]} added, #{counts[:removed]} removed")
    end

    # An example file with the columns an upload reads.
    def bulk_template
      csv = CSV.generate do |rows|
        rows << HIERARCHY_COLUMNS.keys
        %w[100417 100413].each { |code| rows << ::Funding::CahReference.hierarchy_for(code).values_at(*HIERARCHY_COLUMNS.values) }
      end
      send_data(csv, filename: "relevant-degrees-template.csv", type: "text/csv")
    end

    # Bulk remove: check the selected relevant degrees, then remove them.
    def confirm_bulk_destroy
      @mappings = selected_mappings
      return if @mappings.any?

      index_redirect(filter_params, alert: "Select at least one relevant degree to remove.")
    end

    def bulk_destroy
      mappings = selected_mappings
      return index_redirect(filter_params, alert: "Select at least one relevant degree to remove.") if mappings.empty?

      count = mappings.size
      RelevantDegreeMapping.where(id: mappings.map(&:id)).destroy_all
      index_redirect(filter_params, success: "#{count} relevant #{'degree'.pluralize(count)} removed")
    end

  private

    # The ticked relevant degrees that can still be changed (future years only).
    def selected_mappings
      ids = Array(params[:mapping_ids]).compact_blank
      RelevantDegreeMapping.where(id: ids).includes(:allocation_subject, :academic_cycle)
        .select { |mapping| can_manage_relevant_degrees?(mapping.academic_cycle) }
        .sort_by { |mapping| [mapping.academic_cycle.start_year, mapping.allocation_subject.name, mapping.hecos_code] }
    end

    def index_redirect(filters, flash_hash)
      redirect_to(funding_management_relevant_degrees_path(filters.to_h.compact_blank), flash: flash_hash)
    end

    def bulk_params
      params.fetch(:relevant_degree_bulk_form, {}).permit(:academic_year, :allocation_subject_id, :file)
    end

    def pending_upload
      upload = session[UPLOAD_KEY]
      return if upload.blank?

      cycle = AcademicCycle.for_year(upload["academic_year"].to_i)
      subject = AllocationSubject.find_by(id: upload["allocation_subject_id"])
      return if cycle.nil? || subject.nil?

      PendingUpload.new(academic_cycle: cycle, allocation_subject: subject, file_name: upload["file_name"],
                        hecos_codes: Array(upload["hecos_codes"]), row_count: upload["row_count"].to_i,
                        spacing_differences: upload["spacing_differences"].to_i)
    end

    def list_change(upload)
      ::Funding::RelevantDegreeListChange.new(academic_cycle: upload.academic_cycle, allocation_subject: upload.allocation_subject,
                                              hecos_codes: upload.hecos_codes)
    end

    # The list's filters, kept when moving between its pages and actions.
    def filter_params
      params.slice(*FILTER_KEYS).permit(*FILTER_KEYS).to_h.compact_blank
    end

    def filter_subject
      return @filter_subject if defined?(@filter_subject)

      @filter_subject = (AllocationSubject.find_by(id: params[:itt_subject]) if params[:itt_subject].present?)
    end

    def year_scope
      all_years? ? RelevantDegreeMapping.all : RelevantDegreeMapping.where(academic_cycle:)
    end

    # The relevant degrees the filters match, newest year first, then by ITT
    # subject, CAH level 1, 2 and 3, and HECoS label.
    def filtered_mappings
      scope = year_scope.includes(:allocation_subject, :academic_cycle)
      scope = scope.where(allocation_subject: filter_subject) if filter_subject
      scope = scope.where(cah_level_1_code: params[:cah_level_1]) if params[:cah_level_1].present?
      scope = scope.where(cah_level_2_code: params[:cah_level_2]) if params[:cah_level_2].present?
      search = params[:q].to_s.strip.downcase
      mappings = scope.to_a
      if search.present?
        mappings = mappings.select { |mapping| mapping.hecos_code.include?(search) || mapping.hierarchy[:hecos_label].to_s.downcase.include?(search) }
      end
      mappings.sort_by do |mapping|
        [-mapping.academic_cycle.start_year, mapping.allocation_subject.name, *::Funding::RelevantDegreeListChange.sort_key(mapping.hierarchy)]
      end
    end

    # [[label, code], …] for the CAH level 1 categories with relevant degrees in the year.
    def level_1_filter_options
      year_scope.distinct.pluck(:cah_level_1_code).sort.map { |code| ["#{::Funding::CahReference.level_1_name(code)} (#{code})", code] }
    end

    # The same for CAH level 2, within the chosen CAH level 1.
    def level_2_filter_options
      scope = year_scope
      scope = scope.where(cah_level_1_code: params[:cah_level_1]) if params[:cah_level_1].present?
      scope.distinct.pluck(:cah_level_2_code).sort.map { |code| ["#{::Funding::CahReference.level_2_name(code)} (#{code})", code] }
    end

    def download_file_name
      year = all_years? ? "all academic years" : academic_cycle&.label
      "#{[filter_subject&.name, 'relevant degrees', year].compact.join(' - ')}.csv"
    end

    def all_years?
      params[:academic_year].to_s == "all"
    end

    def set_academic_cycle
      return if all_years?

      year = params[:academic_year].presence&.to_i
      @academic_cycle = (AcademicCycle.for_year(year) if year) ||
        helpers.addable_cycles.min_by(&:start_year) ||
        AcademicCycle.current
    end

    attr_reader :academic_cycle

    def can_manage_relevant_degrees?(cycle)
      helpers.funding_year_editable?(cycle)
    end

    def draft
      session[DRAFT_KEY] ||= {}
    end

    def reset_draft
      session.delete(DRAFT_KEY)
    end

    def set_step
      @step = params[:step]
      if LEGACY_STEPS.key?(@step)
        redirect_to(funding_management_relevant_degree_step_path(step: LEGACY_STEPS[@step], from: params[:from]))
      elsif !STEPS.include?(@step)
        redirect_to(funding_management_new_relevant_degree_path)
      end
    end

    # CAH level 2 is only asked when the level 1 category has more than one.
    def applicable_step?(step)
      step != "cah_level_2" || !cah_level_2_automatic?
    end

    def cah_level_2_automatic?
      ::Funding::CahReference.level_2_options(draft["cah_level_1_code"]).size == 1
    end

    # A new level 1 clears the answers that depend on it; when it has a single
    # level 2 category, the wizard chooses it.
    def apply_cah_level_1_change
      updated = draft.except("cah_level_2_code", "hecos_codes")
      only_level_2 = ::Funding::CahReference.level_2_options(updated["cah_level_1_code"])
      updated["cah_level_2_code"] = only_level_2.first.first if only_level_2.size == 1
      session[DRAFT_KEY] = updated
    end

    def step_template
      "system_admin/relevant_degrees/steps/#{@step}"
    end

    def editing?
      params[:from] == "check"
    end

    def step_form_from_draft
      form = RelevantDegreeStepForm.new(draft.slice(*step_attribute_names))
      form.step = @step
      form
    end

    def step_form(submitted)
      form = RelevantDegreeStepForm.new(draft.slice(*step_attribute_names).merge(submitted.stringify_keys))
      form.step = @step
      form
    end

    def step_attribute_names
      %w[academic_year allocation_subject_id cah_level_1_code cah_level_2_code hecos_codes]
    end

    def submitted_params
      params.fetch(:relevant_degree_step_form, {}).permit(*STEP_FIELDS.fetch(@step, [])).to_h
    end

    def merge_into_draft(submitted)
      session[DRAFT_KEY] = draft.merge(submitted.stringify_keys)
    end

    def next_screen_path(editing: editing?)
      return funding_management_relevant_degree_check_path if editing

      index = STEPS.index(@step)
      next_step = index && STEPS[(index + 1)..].find { |step| applicable_step?(step) }
      next_step ? funding_management_relevant_degree_step_path(step: next_step) : funding_management_relevant_degree_check_path
    end

    def wizard_previous_step
      index = STEPS.index(@step)
      index && STEPS[0...index].rfind { |step| applicable_step?(step) }
    end

    def build_form
      RelevantDegreeMappingForm.new(draft.slice(*step_attribute_names))
    end
  end
end

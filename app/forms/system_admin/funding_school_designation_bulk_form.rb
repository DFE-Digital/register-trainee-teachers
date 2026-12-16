# frozen_string_literal: true

require "csv"

module SystemAdmin
  # CSV bulk upload for Funding schools management: one academic year, one
  # designation and a file of schools.
  #
  # The file has the COLUMNS (Academic year, URN, Establishment Name,
  # Establishment Status, Region, LA Name, Town, Postcode, Comments), in any
  # order, as named in a Get Information about Schools (GIAS) export. Only URN
  # is needed. An Academic year must be the year chosen. A file with one URN per
  # line and no header row also works.
  #
  # Checking the file (`rows`) saves nothing. Each row is checked with the same
  # rules as adding one school, except that a school not in Register yet is
  # added to Register from the file, which then needs its Establishment Name,
  # and a school closed in Register is added with a note. A row is not added if
  # its URN is repeated. An Establishment Status other than
  # Open, such as Closed, gives a note, as do a name, town, postcode, LA name
  # and region that differ from Register's (Register's are kept).
  #
  # Saving (`add!`) takes the URNs from the check page, as `urns`, and checks
  # each one again before adding it. It also takes each school's details from
  # the file, as `details`: they make a new school, or fill in the LA name and
  # region where Register has none. Each school's notes, and the file's
  # Comments, are saved as the comments on its place on the list.
  class FundingSchoolDesignationBulkForm
    include ActiveModel::Model

    def self.model_name = ActiveModel::Name.new(self, nil, "FundingSchoolDesignationBulkForm")

    MAX_ROWS = 10_000
    # Who the school is, then where it is, from the broadest place down.
    COLUMNS = {
      academic_year: "Academic year",
      urn: "URN",
      name: "Establishment Name",
      status: "Establishment Status",
      region: "Region",
      la_name: "LA Name",
      town: "Town",
      postcode: "Postcode",
      comments: "Comments",
    }.freeze
    # Headers as `header_key` reads them, including GIAS's own names.
    HEADERS = {
      "academicyear" => :academic_year,
      "year" => :academic_year,
      "urn" => :urn,
      "establishmentname" => :name,
      "schoolname" => :name,
      "name" => :name,
      "laname" => :la_name,
      "la" => :la_name,
      "localauthority" => :la_name,
      "localauthorityname" => :la_name,
      "town" => :town,
      "region" => :region,
      "gorname" => :region,
      "postcode" => :postcode,
      "establishmentstatus" => :status,
      "establishmentstatusname" => :status,
      "status" => :status,
      "comments" => :comments,
      "comment" => :comments,
      "notes" => :comments,
    }.freeze

    # The columns Register holds for a school, with how a note names them.
    SCHOOL_FIELDS = { name: "name", region: "region", la_name: "LA name", town: "town", postcode: "postcode" }.freeze
    # The details Register fills in for a school it has, from the file.
    DETAIL_FIELDS = %i[la_name region].freeze
    MAX_DETAIL_LENGTH = 255
    MAX_COMMENTS_LENGTH = 2_000
    NEW_SCHOOL_NOTE = "Not in Register yet: the school will be added to Register from the file"

    # A row of the file. `line` is its line in the file (the header is line 1).
    # Each value falls back to Register's when the file has none.
    Row = Struct.new(:line, *COLUMNS.keys, :school, :new_school, :reason, :notes, keyword_init: true) do
      def addable? = reason.nil?

      def new_school? = new_school.present?

      def shown(key)
        value = self[key].presence
        value ||= school.public_send(key) if school && SCHOOL_FIELDS.key?(key)
        value.presence
      end
    end

    attr_accessor :academic_year, :designation, :file, :urns, :details, :created_by
    attr_reader :added, :added_to_register, :not_added

    validate :validate_academic_year
    validate :validate_designation
    validate :validate_file, unless: -> { saving? }
    validate :validate_urns, if: -> { saving? }

    def academic_cycle
      return if academic_year.blank?
      return @academic_cycle if @academic_cycle_year == academic_year

      @academic_cycle_year = academic_year
      @academic_cycle = AcademicCycle.for_year(academic_year.to_i)
    end

    def designation_label
      return unless FundingSchoolDesignation.designations.key?(designation.to_s)

      FundingSchoolDesignation.new(designation:).designation_label
    end

    def file_name
      file.try(:original_filename).to_s
    end

    # Whether the file has a header row (otherwise it is one URN per line).
    def header_row?
      parsed_table
      @header_row
    end

    # The file's rows, each checked, in file order.
    def rows
      @rows ||= check_rows(file_rows)
    end

    def rows_to_add = rows.select(&:addable?)

    def rows_not_added = rows.reject(&:addable?)

    # The file's details for the rows to add, by URN, as JSON for the check
    # page to send back: everything for a new school, else the LA name and
    # region.
    def details_json
      rows_to_add.each_with_object({}) { |row, details|
        keys = row.new_school? ? SCHOOL_FIELDS.keys : DETAIL_FIELDS
        values = keys.index_with { |key| row[key].presence }.compact
        values[:comments] = saved_comments(row).presence
        details[row.urn] = values.compact if values.compact.any?
      }.to_json
    end

    # What's saved as the comments on a school's place on the list: its notes,
    # then the file's Comments.
    def saved_comments(row)
      notes = row.notes.map { |note| note == NEW_SCHOOL_NOTE ? "Added to Register from a CSV upload" : note }
      [*notes, row.comments.presence].compact.join("; ")
    end

    # Adds the schools for `urns`, each checked again. Sets `added` (Schools)
    # and `not_added` (how many could no longer be added), and returns `added`.
    # Returns nil if the form isn't valid.
    def add!
      return unless valid?

      list = urn_list
      schools, designated = lookups(list)
      @added = []
      @added_to_register = 0
      @not_added = 0

      ActiveRecord::Base.transaction do
        list.each do |urn|
          school = school_to_add(urn, schools, designated)
          if school
            comments = details_by_urn.dig(urn, "comments").to_s.strip.first(MAX_COMMENTS_LENGTH).presence if details_by_urn[urn].is_a?(Hash)
            FundingSchoolDesignation.create!(school:, academic_cycle:, designation:, created_by:, comments:)
            designated << school.id
            @added << school
          else
            @not_added += 1
          end
        end
      end

      @added
    end

  private

    def saving? = !urns.nil?

    def urn_list = urns.to_s.split.uniq

    def details_by_urn
      @details_by_urn ||= begin
        parsed = JSON.parse(details.to_s)
        parsed.is_a?(Hash) ? parsed : {}
      rescue JSON::ParserError
        {}
      end
    end

    # The school to add for a URN, checked again: Register's, with its LA name
    # and region filled in from the file, or a new one made from the file.
    def school_to_add(urn, schools, designated)
      result = resolve(urn, schools, designated)
      values = clean_details(details_by_urn[urn])

      if result.ok?
        fill_school_details(result.school, values)
        result.school
      elsif result.missing && values[:name]
        @added_to_register += 1
        School.create!(values.merge(urn:))
      end
    end

    def clean_details(values)
      return {} unless values.is_a?(Hash)

      SCHOOL_FIELDS.keys.index_with { |key| values[key.to_s].to_s.squish.first(MAX_DETAIL_LENGTH).presence }.compact
    end

    # Saves the file's LA name and region where Register has none.
    def fill_school_details(school, values)
      updates = values.slice(*DETAIL_FIELDS).select { |key, _value| school.public_send(key).blank? }
      school.update!(updates) if updates.any?
    end

    # The rows with something in them, as Rows of the file's values.
    def file_rows
      return @file_rows if defined?(@file_rows)
      return @file_rows = [] unless parsed_table.is_a?(Array)

      columns = column_indexes
      first = @header_row ? 1 : 0
      @file_rows = parsed_table.each_with_index.drop(first).filter_map do |cells, index|
        # A download marks a value like "=x" as text with a leading "'".
        values = columns.transform_values { |column| cells[column].to_s.strip.sub(/\A'(?=[=+\-@])/, "") }
        next if values.values.all?(&:blank?)

        Row.new(line: index + 1, **values)
      end
    end

    def check_rows(file_rows)
      schools, designated = lookups(file_rows.map(&:urn))
      seen = {}

      file_rows.each do |row|
        row.reason = row_reason(row, seen, schools, designated)
        row.notes = row_notes(row) if row.addable?
        seen[row.urn] ||= row.line if row.urn.present?
      end
    end

    def row_reason(row, seen, schools, designated)
      return "Enter a URN" if row.urn.blank?
      return "URN is also on row #{seen[row.urn]}" if seen.key?(row.urn)

      year_reason = academic_year_reason(row.academic_year)
      return year_reason if year_reason

      result = resolve(row.urn, schools, designated)
      row.school = result.school
      return new_school_reason(row) if result.missing
      return result.error unless result.ok?

      nil
    end

    # An Academic year in the file, such as "2027 to 2028", "2027/28" or
    # "2027", must be the year chosen.
    def academic_year_reason(given)
      return if given.blank? || academic_cycle.nil?

      start_year = given[/\d{4}/]&.to_i
      return "Academic year “#{given}” is not a year, such as #{academic_cycle.label}" if start_year.nil?
      return if start_year == academic_cycle.start_year

      "Academic year is “#{given}”, but this upload is for #{academic_cycle.label}"
    end

    # A school not in Register yet is added from the file, so needs a name.
    def new_school_reason(row)
      return "URN #{row.urn} isn’t in Register. Add its Establishment Name to the file so the school can be added." if row.name.blank?

      row.new_school = true
      nil
    end

    def row_notes(row)
      notes = [(NEW_SCHOOL_NOTE if row.new_school?), status_note(row.status)].compact
      return notes if row.new_school?

      school = row.school
      notes << "Closed in Register on #{school.close_date.to_fs(:govuk)}" if school.close_date
      SCHOOL_FIELDS.each do |key, label|
        registered = school.public_send(key)
        notes << "Register has the #{label} “#{registered}”" if differs?(row[key], registered)
      end
      notes
    end

    def differs?(given, registered)
      given.present? && registered.present? && compact(given) != compact(registered)
    end

    def compact(value)
      value.to_s.downcase.gsub("&", "and").gsub(/[^a-z0-9]/, "")
    end

    def status_note(status)
      case status_key(status)
      when "", "open" then nil
      when "closed" then "The file gives the Establishment Status as Closed"
      else "Establishment Status is “#{status}”"
      end
    end

    def status_key(status)
      status.to_s.downcase.squish
    end

    def resolve(urn, schools, designated)
      ::Funding::ResolveSchoolForDesignation.call(urn: urn, academic_cycle: academic_cycle, schools: schools, designated_school_ids: designated, allow_closed: true)
    end

    # Register's schools for the URNs, by URN, and the IDs of those already on
    # the year's list.
    def lookups(urns)
      schools = School.where(urn: urns.compact_blank.uniq).index_by(&:urn)
      designated = if academic_cycle
                     FundingSchoolDesignation.where(academic_cycle: academic_cycle, school_id: schools.values.map(&:id)).pluck(:school_id).to_set
                   else
                     Set.new
                   end
      [schools, designated]
    end

    # Which column holds each value. With no header row, the URN is the first.
    def column_indexes
      return { urn: 0 } unless @header_row

      keys = header_keys
      COLUMNS.keys.filter_map { |key| [key, keys.index(key)] if keys.include?(key) }.to_h
    end

    def header_keys
      parsed_table.first.to_a.map { |header| HEADERS[header_key(header)] }
    end

    def header_key(header)
      header.to_s.downcase.gsub(/[^a-z0-9]/, "")
    end

    def parsed_table
      return @parsed_table if defined?(@parsed_table)

      @parsed_table = file.present? ? CSV.parse(file_content) : nil
      @header_row = header_keys.any? if @parsed_table.is_a?(Array)
      @parsed_table
    rescue CSV::MalformedCSVError, ArgumentError
      @parsed_table = :malformed
    end

    # GIAS exports are often Windows-1252 rather than UTF-8.
    def file_content
      content = file.read.to_s.dup.force_encoding("UTF-8").delete_prefix("﻿")
      content.valid_encoding? ? content : content.force_encoding("Windows-1252").encode("UTF-8")
    end

    def validate_academic_year
      cycle = academic_cycle

      if academic_year.blank?
        errors.add(:academic_year, "Select an academic year")
      elsif cycle.nil?
        errors.add(:academic_year, "Select a valid academic year")
      elsif cycle.funding_locked?
        errors.add(:academic_year, "You cannot add schools to a year that is live or has ended")
      elsif cycle.awaiting_publication_approval? || cycle.published?
        errors.add(:academic_year, "You cannot add schools to a year that has been sent for sign-off")
      end
    end

    def validate_designation
      unless FundingSchoolDesignation.designations.key?(designation.to_s)
        errors.add(:designation, "Select whether the schools are disadvantaged or special")
      end
    end

    def validate_file
      if file.blank?
        errors.add(:file, "Select a CSV file to upload")
      elsif !parsed_table.is_a?(Array) || (file_name.present? && !file_name.downcase.end_with?(".csv"))
        errors.add(:file, "The selected file must be a CSV")
      elsif @header_row && header_keys.exclude?(:urn)
        errors.add(:file, "The CSV must have a URN column")
      elsif file_rows.empty?
        errors.add(:file, "The CSV did not contain any schools")
      elsif file_rows.size > MAX_ROWS
        errors.add(:file, "The CSV must have #{ActiveSupport::NumberHelper.number_to_delimited(MAX_ROWS)} rows or fewer")
      end
    end

    def validate_urns
      errors.add(:urns, "There are no schools to add") if urn_list.empty?
    end
  end
end

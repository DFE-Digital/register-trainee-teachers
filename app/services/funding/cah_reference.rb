# frozen_string_literal: true

module Funding
  # Read-only access to the Common Aggregation Hierarchy (CAH) and its HECoS
  # mapping from the dfe-reference-data gem, shaped for the Relevant degree CAH
  # management screens: CAH level 1 → level 2 → the HECoS codes underneath.
  class CahReference
    CAH = DfE::ReferenceData::CommonAggregationHierarchy

    # The columns of a relevant degree list, as headed in its CSV, and the
    # hierarchy_for key behind each: a HECoS code, then the CAH level 3, 2 and 1
    # categories it sits under, each as a code and a label.
    HIERARCHY_COLUMNS = {
      "HECoS Code" => :hecos_code,
      "HECoS Label" => :hecos_label,
      "CAH3 Code" => :cah_level_3_code,
      "CAH3 Label" => :cah_level_3_name,
      "CAH2 Code" => :cah_level_2_code,
      "CAH2 Label" => :cah_level_2_name,
      "CAH1 Code" => :cah_level_1_code,
      "CAH1 Label" => :cah_level_1_name,
    }.freeze

    class << self
      # [[code, name], …] sorted by code — the CAH level 1 options.
      def level_1_options
        CAH::CAH_CATEGORIES_L1.all.map { |l1| [l1.id, titleize(l1.name)] }.sort_by(&:first)
      end

      # [[code, name], …] — the CAH level 2 children of a level 1 code.
      def level_2_options(level_1_code)
        return [] if level_1_code.blank?

        l1 = CAH::CAH_CATEGORIES_L1.one(level_1_code)
        return [] if l1.nil?

        l1.l2_children.filter_map { |l2_id|
          l2 = CAH::CAH_CATEGORIES_L2.one(l2_id)
          [l2.id, titleize(l2.name)] if l2
        }
      end

      # [[hecos_code, "Name (code)"], …] — the HECoS codes that sit under a CAH
      # level 2 (via its level 3 children), with names from the degrees reference.
      def hecos_options(level_2_code)
        hecos_codes_for(level_2_code).map { |code| [code, "#{hecos_name(code)} (#{code})"] }.sort_by { |_c, label| label }
      end

      def hecos_codes_for(level_2_code)
        return [] if level_2_code.blank?

        l2 = CAH::CAH_CATEGORIES_L2.one(level_2_code)
        return [] if l2.nil?

        l3_ids = l2.l3_children
        CAH::HECOS_CAH_SUBJECT_MAPPINGS.all.select { |m| l3_ids.include?(m.cah_l3_id) }.map(&:id)
      end

      def level_1_name(code)
        l1 = CAH::CAH_CATEGORIES_L1.one(code) if code.present?
        l1 ? titleize(l1.name) : code
      end

      def level_2_name(code)
        l2 = CAH::CAH_CATEGORIES_L2.one(code) if code.present?
        l2 ? titleize(l2.name) : code
      end

      def hecos_name(code)
        hecos_names[code] || code
      end

      def valid_level_1?(code) = level_1_options.any? { |c, _| c == code }
      def valid_level_2?(level_1_code, code) = level_2_options(level_1_code).any? { |c, _| c == code }

      def level_3_name(code)
        l3 = CAH::CAH_CATEGORIES_L3.one(code) if code.present?
        l3 ? titleize(l3.name) : code
      end

      # [level_1_code, level_2_code] for a HECoS code, from the CAH level 3
      # category it maps to (for example CAH07-02-01 → CAH07, CAH07-02). Nil for
      # a code the CAH doesn't map. Each HECoS code maps to one category.
      def cah_codes_for_hecos(hecos_code)
        hierarchy = hierarchy_for(hecos_code)
        return if hierarchy.nil?

        level_1_code, level_2_code = hierarchy.values_at(:cah_level_1_code, :cah_level_2_code)
        [level_1_code, level_2_code] if valid_level_2?(level_1_code, level_2_code)
      end

      # A HECoS code with the CAH level 3, 2 and 1 categories it sits under, as
      # the HIERARCHY_COLUMNS keys. Also gives :hecos_reference_label, the HECoS
      # label as HESA writes it (for example "chemistry"). Nil for a code the CAH
      # doesn't map.
      def hierarchy_for(hecos_code)
        mapping = CAH::HECOS_CAH_SUBJECT_MAPPINGS.one(hecos_code.to_s.strip) if hecos_code.present?
        level_3 = CAH::CAH_CATEGORIES_L3.one(mapping.cah_l3_id) if mapping
        return if level_3.nil?

        {
          hecos_code: mapping.id, hecos_label: hecos_name(mapping.id), hecos_reference_label: mapping.hecos_subject,
          cah_level_3_code: level_3.id, cah_level_3_name: titleize(level_3.name),
          cah_level_2_code: level_3.l2, cah_level_2_name: level_2_name(level_3.l2),
          cah_level_1_code: level_3.l1, cah_level_1_name: level_1_name(level_3.l1)
        }
      end

      # How many HECoS codes sit under a CAH level 1 category.
      def hecos_count_for_level_1(level_1_code)
        @hecos_counts ||= {}
        @hecos_counts[level_1_code] ||= level_2_options(level_1_code).sum { |code, _name| hecos_codes_for(code).size }
      end

      # True when two labels are the same, ignoring case and spacing, as in
      # "engineering (non- specific)" and "Engineering (Non-specific)".
      def same_label?(label, other) = compact_label(label) == compact_label(other)

      # True when two labels differ only in spacing.
      def spacing_difference?(label, other)
        same_label?(label, other) && label.to_s.downcase.squish != other.to_s.downcase.squish
      end

    private

      def compact_label(label) = label.to_s.downcase.gsub(/\s+/, "")

      def hecos_names
        @hecos_names ||= DfEReference::DegreesQuery::SUBJECTS.all.each_with_object({}) do |subject, hash|
          code = subject.try(:hecos_code)
          hash[code] = subject.name if code.present?
        end
      end

      def titleize(name) = name.to_s.split.map(&:capitalize).join(" ")
    end
  end
end

# frozen_string_literal: true

module SystemAdmin
  module RelevantDegreesHelper
    # How much of each CAH level 1 category the relevant degrees cover, as in
    # "all 52 HECoS codes in Physical Sciences (CAH07) and 24 of 109 in
    # Engineering And Technology (CAH10)".
    def relevant_degree_coverage(mappings)
      groups = mappings.group_by { |mapping| mapping.hierarchy[:cah_level_1_code] }.sort_by(&:first)
      groups.each_with_index.map { |(code, items), index|
        total = ::Funding::CahReference.hecos_count_for_level_1(code)
        count = items.size == total ? "all #{total}" : "#{items.size} of #{total}"
        "#{count}#{' HECoS codes' if index.zero?} in #{::Funding::CahReference.level_1_name(code)} (#{code})"
      }.to_sentence
    end

    # The Add, Remove or No change tag on the upload check page.
    def relevant_degree_change_tag(change)
      text, colour = { add: %w[Add green], remove: %w[Remove red], no_change: ["No change", "grey"] }.fetch(change)
      govuk_tag(text:, colour:)
    end
  end
end

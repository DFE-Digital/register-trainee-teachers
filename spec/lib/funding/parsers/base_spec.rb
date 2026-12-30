# frozen_string_literal: true

require "rails_helper"

module Funding
  module Parsers
    describe Base do
      describe ".required_headers" do
        it "raises NotImplementedError" do
          expect { described_class.required_headers }.to raise_error(NotImplementedError, "implement in subclass")
        end
      end
    end
  end
end

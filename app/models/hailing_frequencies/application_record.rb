# frozen_string_literal: true

module HailingFrequencies
  # The base of the engine's models (tables with the +hf_+ prefix).
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end

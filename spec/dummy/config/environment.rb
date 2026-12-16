# frozen_string_literal: true

require_relative "application"

Rails.application.initialize!

Rails.application.routes.draw do
  HailingFrequencies.draw_well_known(self)
  mount HailingFrequencies::Engine => "/fedi"
end

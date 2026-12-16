# frozen_string_literal: true

class AddOwnAddressesAndFeedsToHailingFrequencies < ActiveRecord::Migration[7.1]
  def change
    add_column :hf_actors, :uri, :string, limit: 512
    add_index :hf_actors, :uri, unique: true, length: 255

    add_column :hf_items, :uri, :string, limit: 512
    add_column :hf_items, :delivered, :boolean, null: false, default: true
    add_index :hf_items, :uri, unique: true, length: 255

    add_column :hf_followings, :last_error, :string, limit: 512

    add_column :hf_inbounds, :key, :string
    add_column :hf_inbounds, :data, :json
    add_index :hf_inbounds, %i[actor_id kind key]

    add_column :hf_deliveries, :activity_type, :string, limit: 64
    add_column :hf_deliveries, :activity_uri, :string, limit: 512
    add_column :hf_deliveries, :http_status, :integer
    add_index :hf_deliveries, :created_at
  end
end

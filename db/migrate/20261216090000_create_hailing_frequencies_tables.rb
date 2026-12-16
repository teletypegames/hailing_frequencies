# frozen_string_literal: true

class CreateHailingFrequenciesTables < ActiveRecord::Migration[7.1]
  def change
    create_table :hf_actors do |t|
      t.string :domain, null: false
      t.string :handle, null: false
      t.string :actor_type, null: false, default: "Service"
      t.string :owner_ref
      t.string :name
      t.text :summary
      t.string :url, limit: 512
      t.string :icon_url, limit: 512
      t.string :image_url, limit: 512
      t.string :attributed_to, limit: 512
      t.boolean :discoverable, null: false, default: true
      t.boolean :enabled, null: false, default: true
      t.text :public_key, null: false
      t.text :private_key, null: false
      t.datetime :deleted_at
      t.timestamps
    end
    add_index :hf_actors, %i[domain handle], unique: true
    add_index :hf_actors, :owner_ref, unique: true

    create_table :hf_followers do |t|
      t.references :actor, null: false, foreign_key: { to_table: :hf_actors }
      t.string :uri, null: false, limit: 512
      t.string :inbox, null: false, limit: 512
      t.string :shared_inbox, limit: 512
      t.string :domain, null: false
      t.timestamps
    end
    add_index :hf_followers, %i[actor_id uri], unique: true, length: { uri: 255 }
    add_index :hf_followers, :uri, length: 255

    create_table :hf_followings do |t|
      t.references :actor, null: false, foreign_key: { to_table: :hf_actors }
      t.string :uri, null: false, limit: 512
      t.string :handle
      t.string :inbox, null: false, limit: 512
      t.string :state, null: false, default: "pending"
      t.string :token, null: false
      t.timestamps
    end
    add_index :hf_followings, %i[actor_id uri], unique: true, length: { uri: 255 }

    create_table :hf_items do |t|
      t.references :actor, null: false, foreign_key: { to_table: :hf_actors }
      t.string :key, null: false
      t.string :object_type, null: false, default: "Note"
      t.string :object_uri, limit: 512
      t.string :visibility, null: false, default: "public"
      t.string :name
      t.text :summary
      t.text :content
      t.string :url, limit: 512
      t.string :in_reply_to, limit: 512
      t.json :recipients
      t.json :tags
      t.json :attachments
      t.integer :likes_count, null: false, default: 0
      t.integer :announces_count, null: false, default: 0
      t.integer :replies_count, null: false, default: 0
      t.datetime :published_at, null: false
      t.datetime :deleted_at
      t.timestamps
    end
    add_index :hf_items, %i[actor_id key], unique: true
    add_index :hf_items, :url, length: 255
    add_index :hf_items, %i[actor_id published_at]

    create_table :hf_reactions do |t|
      t.references :item, null: false, foreign_key: { to_table: :hf_items }
      t.string :kind, null: false
      t.string :actor_uri, null: false, limit: 512
      t.string :activity_uri, limit: 512
      t.timestamps
    end
    add_index :hf_reactions, %i[item_id kind actor_uri], unique: true, length: { actor_uri: 255 }
    add_index :hf_reactions, :activity_uri, length: 255

    create_table :hf_remote_actors do |t|
      t.string :uri, null: false, limit: 512
      t.string :key_id, null: false, limit: 512
      t.text :public_key, null: false
      t.string :inbox, null: false, limit: 512
      t.string :shared_inbox, limit: 512
      t.string :handle
      t.string :name
      t.string :url, limit: 512
      t.string :icon_url, limit: 512
      t.string :actor_type
      t.datetime :fetched_at, null: false
      t.timestamps
    end
    add_index :hf_remote_actors, :uri, unique: true, length: 255
    add_index :hf_remote_actors, :key_id, unique: true, length: 255
    add_index :hf_remote_actors, :handle

    create_table :hf_inbounds do |t|
      t.references :actor, null: false, foreign_key: { to_table: :hf_actors }
      t.references :item, foreign_key: { to_table: :hf_items }
      t.string :kind, null: false
      t.string :object_uri, null: false, limit: 512
      t.string :in_reply_to, limit: 512
      t.string :author_uri, null: false, limit: 512
      t.string :author_handle
      t.string :author_name
      t.string :author_url, limit: 512
      t.string :author_icon_url, limit: 512
      t.string :visibility, null: false, default: "public"
      t.string :url, limit: 512
      t.text :summary
      t.text :content
      t.text :text
      t.json :attachments
      t.datetime :published_at
      t.datetime :deleted_at
      t.datetime :hidden_at
      t.timestamps
    end
    add_index :hf_inbounds, %i[actor_id object_uri], unique: true, length: { object_uri: 255 }
    add_index :hf_inbounds, :object_uri, length: 255
    add_index :hf_inbounds, %i[author_uri created_at], length: { author_uri: 255 }

    create_table :hf_deliveries do |t|
      t.references :actor, null: false, foreign_key: { to_table: :hf_actors }
      t.string :inbox, null: false, limit: 512
      t.text :body, null: false
      t.string :status, null: false, default: "pending"
      t.integer :attempts, null: false, default: 0
      t.string :last_error, limit: 512
      t.datetime :next_attempt_at
      t.datetime :sent_at
      t.timestamps
    end
    add_index :hf_deliveries, %i[status next_attempt_at]

    create_table :hf_blocks do |t|
      t.string :scope, null: false
      t.string :value, null: false, limit: 512
      t.string :reason
      t.timestamps
    end
    add_index :hf_blocks, %i[scope value], unique: true, length: { value: 255 }
  end
end

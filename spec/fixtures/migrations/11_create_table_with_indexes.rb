# SAFE: a brand-new table has no readers or writers yet — anything goes.
class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, index: true
      t.string :kind, null: false, default: "generic"
      t.jsonb :payload, null: false, default: {}
      t.timestamps
      t.index [:user_id, :created_at]
    end
  end
end

# SAFE: the column was ignored in the previous release, so no reader selects it.
class DropUsersLegacyFlag < ActiveRecord::Migration[8.1]
  def change
    # safety: ignored_columns for :legacy_flag deployed in release 2026.27
    remove_column :users, :legacy_flag
  end
end

# UNSAFE: renames break every reader deployed before the rename.
class RenameEventsToActivities < ActiveRecord::Migration[8.1]
  def change
    rename_table :events, :activities
  end
end

class AddColorSchemeToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :color_scheme, :string, default: "system", null: false
  end
end

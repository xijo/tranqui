require "test_helper"

class TagTest < ActiveSupport::TestCase
  test "normalizes names" do
    assert_equal "lektion-4", Tag.normalize("  Lektion   4 ")
    assert_equal "lektion-4", users(:two).tags.create!(name: "Lektion 4").name
  end

  test "names are unique per user" do
    assert_not users(:one).tags.new(name: "Lektion 1").valid?
    assert users(:two).tags.new(name: "Lektion 1").valid?
  end
end

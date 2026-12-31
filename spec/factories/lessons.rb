FactoryBot.define do
  factory :lesson do
    user
    sequence(:title) { "Kapitel #{it}" }
  end
end

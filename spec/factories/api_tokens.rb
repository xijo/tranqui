FactoryBot.define do
  factory :api_token do
    user
    name { "Claude Code" }
  end
end

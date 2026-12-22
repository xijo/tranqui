FactoryBot.define do
  factory :user do
    sequence(:email) { "user#{it}@example.com" }
    password { "password" }
    approved_at { Time.current }

    trait :pending do
      approved_at { nil }
    end

    trait :admin do
      admin { true }
    end
  end
end

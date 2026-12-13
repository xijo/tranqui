FactoryBot.define do
  factory :invitation do
    created_by factory: %i[user admin]
  end
end

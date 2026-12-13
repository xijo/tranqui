FactoryBot.define do
  factory :card do
    user
    es { "el perro" }
    de { "der Hund" }

    trait :cloze do
      es { "Ella {{es}} de Alemania y {{está}} en Madrid." }
      de { "Sie ist aus Deutschland und ist in Madrid." }
    end
  end
end

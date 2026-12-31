require "rails_helper"

RSpec.describe Lesson do
  let(:user) { create(:user) }

  it "requires a title that is unique per user and appends new lessons" do
    first = create(:lesson, user:, title: " Kapitel 1 ")
    expect(first.title).to eq("Kapitel 1")
    expect(build(:lesson, user:, title: "Kapitel 1")).not_to be_valid
    expect(build(:lesson, title: "Kapitel 1")).to be_valid
    expect(create(:lesson, user:, title: "Kapitel 2").position).to eq(first.position + 1)
  end

  it "adds only the user's own cards, each once" do
    lesson = create(:lesson, user:)
    mine = create(:card, user:)
    foreign = create(:card, es: "el gato")
    lesson.add_cards([ mine ])
    lesson.add_cards([ mine.id, foreign.id ])
    expect(lesson.cards).to eq([ mine ])
  end

  it "keeps its cards when deleted, and leaves a deleted card's lessons" do
    lesson = create(:lesson, user:)
    card = create(:card, user:)
    lesson.add_cards([ card ])
    lesson.destroy!
    expect(card.reload).to be_persisted

    other = create(:lesson, user:)
    other.add_cards([ card ])
    card.destroy!
    expect(other.cards.reload).to be_empty
  end

  it "moves up and down among the user's lessons" do
    a, b, c = create_list(:lesson, 3, user:)
    c.move!("up")
    expect(user.lessons.ordered).to eq([ a, c, b ])
    a.move!("up")
    a.move!("down")
    expect(user.lessons.ordered).to eq([ c, a, b ])
  end

  it "offers the lesson practiced last that is not done yet" do
    done, open, untouched = create_list(:lesson, 3, user:)
    done_card = create(:card, user:, es: "el sol", directions: %w[de_es])
    open_card = create(:card, user:, es: "la luna")
    done.add_cards([ done_card ])
    open.add_cards([ open_card ])
    untouched.add_cards([ create(:card, user:, es: "el mar") ])

    travel_to(2.days.ago) { open_card.review_items.first.review!(3) }
    done_card.review_items.first.update!(state: Scheduler::State::REVIEW, stability: 30, reps: 5)
    done_card.review_items.first.review_logs.create!(rating: 3, reviewed_at: 1.hour.ago)

    expect(user.lessons.last_reviewed_at.keys).to contain_exactly(done.id, open.id)
    expect(user.lessons.to_continue).to eq(open)
    expect(create(:user).lessons.to_continue).to be_nil
  end
end

require "rails_helper"

RSpec.describe SyncLesson do
  let(:author) { create(:user) }
  let(:subscriber) { create(:user) }
  let(:source) { create(:lesson, user: author, title: "Kapitel 3").tap { it.share!; it.add_cards([ perro, gato ]) } }
  let(:perro) { create(:card, user: author, es: "el perro", de: "der Hund", hint: "Tier", tag_names: %w[tiere]) }
  let(:gato) { create(:card, user: author, es: "el gato", de: "die Katze", directions: %w[es_de]) }
  let!(:lesson) { SubscribeToLesson.call(user: subscriber, share_token: source.share_token).lesson }

  def sync = described_class.call(lesson: lesson.reload)
  def copy_of(card) = subscriber.cards.find_by(source_card: card)

  it "copies the source cards without tags, with their directions" do
    expect(lesson.cards.map(&:es)).to eq([ "el perro", "el gato" ])
    expect(copy_of(perro)).to have_attributes(de: "der Hund", hint: "Tier", tag_names: [], user: subscriber)
    expect(copy_of(gato).review_items.map(&:direction)).to eq(%w[es_de])
    expect(lesson.lesson_cards.pluck(:source_card_id)).to contain_exactly(perro.id, gato.id)
  end

  it "adds new source cards and takes over edits, keeping progress" do
    copy = copy_of(perro)
    copy.review_items.first.review!(3)
    perro.update!(de: "der Hund; der Rüde", directions: %w[de_es])
    source.add_cards([ create(:card, user: author, es: "el pez", de: "der Fisch") ])

    sync
    expect(lesson.reload.cards.map(&:es)).to eq([ "el perro", "el gato", "el pez" ])
    copy.reload
    expect([ copy.de, copy.review_items.map(&:direction), copy.review_items.first.reps ]).to eq([ "der Hund; der Rüde", %w[de_es], 1 ])
    expect(copy.edited_locally_at).to be_nil
  end

  it "keeps cards the subscriber edited" do
    copy_of(perro).update!(de: "der Köter")
    copy_of(gato).update!(directions: %w[de_es es_de])
    perro.update!(de: "der Hund (m)")
    gato.update!(de: "die Mieze")

    sync
    expect([ copy_of(perro).de, copy_of(gato).de ]).to eq([ "der Köter", "die Katze" ])
    expect(copy_of(perro).edited_locally_at).to be_present
  end

  it "links a card the subscriber already has instead of copying it, and never overwrites it" do
    lesson.destroy!
    subscriber.cards.destroy_all
    own = create(:card, user: subscriber, es: "El perro", de: "Hund")
    lesson = SubscribeToLesson.call(user: subscriber, share_token: source.share_token).lesson
    expect(lesson.cards).to include(own)
    expect(subscriber.cards.count).to eq(2)

    perro.update!(de: "der Hund (m)")
    described_class.call(lesson:)
    expect(own.reload.de).to eq("Hund")
  end

  it "removes cards that left the source from the lesson, keeps them and the subscriber's own additions" do
    own = create(:card, user: subscriber, es: "el pájaro")
    lesson.add_cards([ own ])
    copy = copy_of(gato)
    source.lesson_cards.find_by(card: gato).destroy!
    perro.destroy!

    sync
    expect(lesson.reload.cards).to contain_exactly(own)
    expect(copy.reload).to be_persisted
    expect(subscriber.cards.count).to eq(3)
  end

  it "does nothing once the source isn't shared anymore or was deleted" do
    source.unshare!
    source.add_cards([ create(:card, user: author, es: "el pez") ])
    expect { sync }.not_to(change { lesson.reload.cards.count })
    expect(lesson.reload).to be_subscribed
    expect(lesson).not_to be_following

    source.destroy!
    expect(lesson.reload.source_lesson).to be_nil
    expect(sync).to be_success
    expect(lesson.cards.count).to eq(2)
  end

  it "doesn't bring back cards the subscriber took out, whether removed or deleted" do
    copy_of(perro).update!(lesson_ids: [])
    copy_of(gato).destroy!
    sync
    expect(lesson.reload.cards).to be_empty
    expect(lesson.exclusions.pluck(:source_card_id)).to contain_exactly(perro.id, gato.id)

    lesson.add_cards([ copy_of(perro) ])
    sync
    expect(lesson.reload.cards).to contain_exactly(copy_of(perro))
    expect(lesson.lesson_cards.sole.source_card_id).to eq(perro.id)
    expect(lesson.exclusions.pluck(:source_card_id)).to eq([ gato.id ])
  end

  it "takes cards out without a tombstone when they weren't synced" do
    own = create(:card, user: subscriber, es: "el pájaro")
    lesson.add_cards([ own ])
    expect(lesson.remove_cards([ own, copy_of(perro) ])).to eq(2)
    expect(lesson.exclusions.pluck(:source_card_id)).to eq([ perro.id ])
  end

  it "is due again ten minutes after the last sync" do
    expect(lesson).not_to be_sync_due
    expect(lesson.sync_due?(11.minutes.from_now)).to be(true)
  end
end

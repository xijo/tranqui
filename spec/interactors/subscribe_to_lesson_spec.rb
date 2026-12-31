require "rails_helper"

RSpec.describe SubscribeToLesson do
  let(:author) { create(:user) }
  let(:subscriber) { create(:user) }
  let(:source) { create(:lesson, user: author, title: "Kapitel 3", description: "Familie").tap(&:share!) }

  def subscribe(user = subscriber, token = source.share_token) = described_class.call(user:, share_token: token)

  it "creates a following lesson with a free title, once" do
    create(:lesson, user: subscriber, title: "Kapitel 3")
    result = subscribe

    expect(result).to be_success
    expect(result.lesson).to have_attributes(title: "Kapitel 3 (2)", description: "Familie", source_lesson: source, user: subscriber)
    expect(result.lesson).to be_following
    expect(subscribe.lesson).to eq(result.lesson)
    expect(subscriber.lessons.count).to eq(2)
  end

  it "refuses the author's own lesson and lessons that aren't shared" do
    expect(subscribe(author).error).to eq("Das ist deine eigene Lektion.")
    token = source.share_token
    source.unshare!
    expect(subscribe(subscriber, token).error).to eq("Diese Lektion wird nicht mehr geteilt.")
    expect(subscribe(subscriber, nil)).to be_failure
  end

  it "doesn't let a subscribed lesson be shared on" do
    lesson = subscribe.lesson
    lesson.share!
    expect(lesson.reload).not_to be_shared
  end
end

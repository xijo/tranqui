# Creates a lesson, optionally from a tag: then the tag's cards join the lesson and the title defaults to the tag name.
# The tag stays.
#
# In:  user, attributes (title, description), tag (optional tag name)
# Out: lesson; fails with error when the tag is unknown or the lesson is invalid
class CreateLesson
  include Interactor

  def call
    lesson = context.lesson = context.user.lessons.new(context.attributes.to_h.slice("title", "description", :title, :description))
    if context.tag.present?
      tag = context.user.tags.find_by(name: Tag.normalize(context.tag)) or context.fail!(error: "Unbekannter Tag.")
      lesson.title = tag.name if lesson.title.blank?
    end

    Lesson.transaction do
      context.fail!(error: lesson.errors.full_messages.to_sentence) unless lesson.save
      lesson.add_cards(tag.cards) if tag
    end
  end
end

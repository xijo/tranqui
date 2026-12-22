class Admin::UsersController < Admin::BaseController
  def index
    @pending = User.pending.order(:created_at)
    @users = User.where.not(id: @pending).order(:created_at)
    @card_counts = Card.group(:user_id).count
    @last_practiced = ReviewLog.joins(review_item: :card).group("cards.user_id").maximum(:reviewed_at)
    @invitations = Invitation.includes(:created_by, :used_by).order(created_at: :desc)
  end
end

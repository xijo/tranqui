namespace :invitations do
  desc "Create an invitation link, e.g. for the first account on a new server (NOTE=… names who it is for)"
  task create: :environment do
    invitation = Invitation.create!(note: ENV["NOTE"])
    host = ENV.fetch("APP_HOST", "localhost:3000")
    puts Rails.application.routes.url_helpers.new_registration_url(invitation: invitation.token, host:,
      protocol: Rails.env.production? ? "https" : "http")
  end
end

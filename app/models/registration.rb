# Registration is open via REGISTRATION_OPEN=true, otherwise it needs an invitation.
module Registration
  module_function

  def open?
    ENV["REGISTRATION_OPEN"] == "true"
  end
end

# Content security policy. Everything comes from this host. Importmap and Turbo's progress bar get the nonce.
# daisyUI draws some icons as data: SVG in the CSS. Static files in public/ are served without this header.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src :self
    policy.style_src :self
    policy.img_src :self, :data
    policy.font_src :self, :data
    policy.connect_src :self
    policy.manifest_src :self
    policy.worker_src :self
    policy.object_src :none
    policy.base_uri :self
    policy.form_action :self
    policy.frame_ancestors :none
  end

  # Stable per session: Turbo compares tracked head scripts between pages, and a new nonce on each page would reload them.
  config.content_security_policy_nonce_generator = ->(request) { request.session[:csp_nonce] ||= SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]
end

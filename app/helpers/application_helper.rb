module ApplicationHelper
  ICONS = {
    practice: "1F4DA",
    cards: "1F5C2",
    lessons: "1F4D6",
    add: "2795",
    edit: "270F",
    settings: "2699",
    sign_out: "1F6AA",
    invitation: "1F48C",
    copy: "1F4CB",
    delete: "1F5D1",
    calm: "1F60C",
    logo: "1F1EA-1F1F8",
    password: "1F511",
    welcome: "1F44B",
    success: "2705",
    warning: "26A0",
    speak: "1F50A"
  }.freeze

  # Literal class names, so Tailwind finds them when scanning this file.
  ICON_SIZES = { 5 => "size-5", 6 => "size-6", 7 => "size-7", 16 => "size-16" }.freeze

  # OpenMoji icons are colored, so they are decorative by default. Pass label: for a standalone icon.
  def icon(name, size: 6, label: nil, **options)
    image_tag "openmoji/#{ICONS.fetch(name)}.svg",
      alt: label.to_s, aria: { hidden: label.nil? }, class: [ "inline-block shrink-0", ICON_SIZES.fetch(size), options.delete(:class) ], **options
  end

  COLOR_THEMES = { "light" => "tranqui", "dark" => "tranqui-dark" }.freeze
  THEME_COLORS = { "light" => "#fcfaf5", "dark" => "#1d1b18" }.freeze

  def color_scheme
    authenticated? ? Current.user.color_scheme : "system"
  end

  # The daisyUI theme for <html data-theme>. Without one, the theme follows prefers-color-scheme.
  def color_theme
    COLOR_THEMES[color_scheme]
  end

  # One meta tag per scheme, so the color_scheme Stimulus controller can switch them without a reload.
  def theme_color_meta_tags
    safe_join(THEME_COLORS.map do |scheme, color|
      media = if color_scheme == "system" then "(prefers-color-scheme: #{scheme})"
      else scheme == color_scheme ? "all" : "not all"
      end
      tag.meta(name: "theme-color", content: color, media:, data: { color_scheme: scheme })
    end, "\n")
  end

  def nav_link(label, path, section, icon:, **options)
    active = content_for(:nav).presence&.to_sym == section || controller_name.to_sym == section
    link_to path, class: [ "btn btn-ghost btn-sm gap-1.5", { "btn-active": active } ], aria: { current: ("page" if active) }, **options do
      safe_join([ icon(icon, size: 5), tag.span(label, class: options[:title] ? "sr-only" : ("max-sm:sr-only" unless active)) ])
    end
  end
end

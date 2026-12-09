module ApplicationHelper
  def nav_link(label, path, section, **options)
    active = content_for(:nav).presence&.to_sym == section || controller_name.to_sym == section
    link_to label, path, class: ("active" if active), **options
  end
end

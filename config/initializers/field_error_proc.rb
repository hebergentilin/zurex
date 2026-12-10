# Invalid fields keep their markup (no wrapping div, which breaks flex and grid layouts); the error
# summary at the top of each form says what is wrong, and the field is flagged for assistive tech.
ActionView::Base.field_error_proc = proc do |html_tag, _instance|
  if html_tag =~ /\A<(input|select|textarea)\b/ && html_tag !~ /aria-invalid=/
    html_tag.sub(/\A<(input|select|textarea)\b/, '<\1 aria-invalid="true"').html_safe
  else
    html_tag
  end
end

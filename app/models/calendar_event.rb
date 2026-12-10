# An event imported from Google Calendar. Read only in the app: it is replaced on every import.
# end_on is inclusive (Google's all-day end date is exclusive and is stored minus one day).
class CalendarEvent < ApplicationRecord
  belongs_to :user
  belongs_to :google_calendar_connection, inverse_of: :events

  scope :overlapping, ->(range) { where("calendar_events.start_on <= ? AND calendar_events.end_on >= ?", range.end, range.begin) }
  scope :chronological, -> { order(:start_on, Arel.sql("calendar_events.starts_at ASC NULLS FIRST"), :title) }

  # The days of `range` the event covers.
  def days_within(range)
    ([ start_on, range.begin ].max..[ end_on, range.end ].min).to_a
  end

  def multi_day?
    end_on > start_on
  end

  # "17:30", "Dia todo", or for events over several days "Até 12/12".
  def time_label(day = start_on)
    if all_day? || day != start_on
      multi_day? && day < end_on ? "Até #{I18n.l(end_on, format: '%d/%m')}" : "Dia todo"
    else
      starts_at.strftime("%H:%M")
    end
  end

  def period_label
    return (multi_day? ? "#{I18n.l(start_on, format: '%d/%m')} a #{I18n.l(end_on, format: '%d/%m')}" : "Dia todo") if all_day?

    ends = ends_at.to_date == starts_at.to_date ? ends_at.strftime("%H:%M") : I18n.l(ends_at, format: "%d/%m %H:%M")
    "#{starts_at.strftime('%H:%M')}–#{ends}"
  end
end

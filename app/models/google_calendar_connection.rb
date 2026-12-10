# A user's link to their Google account, used to import the events of their main calendar into the
# Agenda (read only). The OAuth tokens are encrypted at rest.
class GoogleCalendarConnection < ApplicationRecord
  belongs_to :user
  has_many :events, class_name: "CalendarEvent", dependent: :delete_all, inverse_of: :google_calendar_connection

  encrypts :access_token, :refresh_token

  validates :refresh_token, presence: true

  scope :active, -> { where(needs_reconnect: false) }

  def access_token_fresh?(now = Time.current)
    access_token.present? && access_token_expires_at.present? && access_token_expires_at > now + 1.minute
  end
end

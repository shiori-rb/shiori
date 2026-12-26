# frozen_string_literal: true

# Methods defined here are available in every layout and partial.
module DateHelper
  def long_date(date) = date.strftime("%B %-d, %Y")
end

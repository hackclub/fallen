# frozen_string_literal: true

# Attend (https://attend.hackclub.com), Hack Club's event check-in. Someone whose ticket claim staff approve is added
# to Fallen's event there as a participant. Set ATTEND_API_KEY, and ATTEND_EVENT when the event's slug isn't "fallen".
module Attend
  class Error < StandardError; end

  HOST = "https://attend.hackclub.com"

  module_function

  def configured? = ENV["ATTEND_API_KEY"].present?

  def event = ENV.fetch("ATTEND_EVENT", "fallen")

  # Adds them to the event. Attend answers 409 for someone already on it, which is what we wanted anyway.
  def add_participant(first_name:, last_name:, email:)
    response = connection.post("/api/v1/events/#{event}/participants") do |req|
      req.headers["Authorization"] = "Bearer #{ENV.fetch('ATTEND_API_KEY')}"
      req.headers["Content-Type"] = "application/json"
      req.body = { first_name:, last_name:, email: }.to_json
    end
    raise Error, "Attend answered #{response.status}: #{response.body.to_s.truncate(200)}" unless response.success? || response.status == 409
  rescue Faraday::Error => e
    raise Error, "Couldn't reach Attend: #{e.message}"
  end

  def connection
    @connection ||= Faraday.new(url: HOST) do |f|
      f.options.timeout = 10
      f.options.open_timeout = 5
    end
  end
end

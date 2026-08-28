# Sends the digest to everyone due for one (P0-8).
#
# Runs daily and decides per person whether they are due, rather than running
# weekly and monthly variants — one schedule, one code path, and a member who
# switches frequency does not fall into a gap between two jobs.
class DigestMailerJob < ApplicationJob
  queue_as :default

  def perform
    sent = 0
    suppressed = 0

    Person.listed.find_each do |person|
      next unless Retention::Digest.due?(person)

      payload = Retention::Digest.new(person).payload

      # AC 3: suppressed entirely below three items. Note we still stamp
      # last_digest_sent_at, so a quiet week does not accumulate into one
      # enormous digest the moment a third item appears.
      unless payload.worth_sending?
        person.update_columns(last_digest_sent_at: Time.current)
        suppressed += 1
        next
      end

      # deliver_now, not deliver_later: this IS the background job. Enqueuing a
      # second one would add a hop for nothing, and Active Job cannot serialise
      # the payload struct as an argument anyway.
      DigestMailer.weekly(person, payload).deliver_now
      person.update_columns(last_digest_sent_at: Time.current)
      sent += 1
    rescue StandardError => e
      # One member's digest failing must not stop everyone else's.
      Rails.logger.error("[digest] failed for #{person.id}: #{e.class}: #{e.message}")
    end

    Rails.logger.info("[digest] sent=#{sent} suppressed=#{suppressed}")
  end
end

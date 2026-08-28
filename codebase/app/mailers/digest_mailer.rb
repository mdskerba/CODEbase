class DigestMailer < ApplicationMailer
  def weekly(person, payload)
    @person = person
    @payload = payload
    @frequency = Retention::Digest.frequency_for(person)
    @unsubscribe_url = digest_unsubscribe_url(token: person.digest_unsubscribe_token!)
    @settings_url = edit_profile_url

    mail(
      to: person.contact_email,
      subject: subject_for(payload),
      "List-Unsubscribe": "<#{@unsubscribe_url}>",
      "List-Unsubscribe-Post": "List-Unsubscribe=One-Click"
    )
  end

  private

  # A subject that says what is actually inside. "Your weekly digest" is what
  # people learn to skip.
  def subject_for(payload)
    parts = []
    parts << "#{payload.new_members.size} new #{'member'.pluralize(payload.new_members.size)}" if payload.new_members.any?
    parts << "#{payload.new_projects.size} new #{'project'.pluralize(payload.new_projects.size)}" if payload.new_projects.any?

    parts.any? ? "CODEbase: #{parts.join(', ')}" : "CODEbase digest"
  end
end

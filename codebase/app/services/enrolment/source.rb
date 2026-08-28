module Enrolment
  # The interface a real enrolment feed implements. See Enrolment for why this
  # exists before anyone knows whether such a feed is available.
  class Source
    Record = Struct.new(:programme, :cohort_code, :status, :graduation_semester_code,
      keyword_init: true)

    # Look up enrolment for a verified institutional email address.
    # Returns a Record, or nil when nothing is known about this person.
    def find_by_email(_email)
      raise NotImplementedError, "#{self.class} must implement #find_by_email"
    end

    # Whether this source may overwrite what a member said about themselves.
    # Defaults to false: a source has to opt in to being trusted that far.
    def authoritative?
      false
    end
  end
end

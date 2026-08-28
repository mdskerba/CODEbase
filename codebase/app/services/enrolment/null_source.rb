module Enrolment
  # The default while OQ-3 is open: knows nothing, claims nothing, overwrites
  # nothing. Everything stays self-declared.
  class NullSource < Source
    def find_by_email(_email) = nil
  end
end

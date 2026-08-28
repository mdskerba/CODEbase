# OQ-3: "Is enrolment data available via API to derive programme, cohort and
# status?" That question belongs to university IT and is unresolved. This module
# is the seam its answer drops into.
#
#   Answer "no"  — NullSource stays wired in, everything is self-declared, and
#                  the PRD accepts that status accuracy will drift.
#   Answer "yes" — implement Enrolment::Source against the real API and assign
#                  it to Enrolment.source in an initializer.
#
# Either way it is a configuration change, not a migration.
module Enrolment
  def self.source
    @source ||= NullSource.new
  end

  def self.source=(value)
    @source = value
  end

  # Applies whatever the source knows, without ever clobbering a member's own
  # answer unless the source is authoritative. The failure this guards against
  # is a partial or stale feed silently overwriting what someone typed about
  # themselves — which is worse than having no feed at all.
  def self.apply_to(person, email:)
    record = source.find_by_email(email)
    return person if record.nil?

    attributes = {}

    if record.programme.present? && (source.authoritative? || person.programme.blank?)
      attributes[:programme] = record.programme
    end

    if record.cohort_code.present? && (source.authoritative? || person.cohort_id.blank?)
      cohort = Semester.parse(record.cohort_code)
      attributes[:cohort] = cohort if cohort
    end

    if record.graduation_semester_code.present? && person.graduation_semester_id.blank?
      graduation = Semester.parse(record.graduation_semester_code)
      attributes[:graduation_semester] = graduation if graduation
    end

    if record.status.present? && source.authoritative?
      attributes[:status] = record.status
      attributes[:status_source] = "enrolment_record"
    end

    person.assign_attributes(attributes)
    person
  end
end

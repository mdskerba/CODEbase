# The privacy notice is versioned, and every consent record stores the version
# it was given against. When the notice changes materially, bump this constant:
# members whose latest consent predates the current version are re-prompted
# rather than silently carried over.
#
# The notice text itself lives in docs/gdpr/privacy-notice.{en,de}.md.
module PrivacyPolicy
  CURRENT_VERSION = "2026-08-05".freeze

  # Bump this when a change is significant enough that prior consent no longer
  # covers it. Keeping it separate from CURRENT_VERSION means typo fixes and
  # rewording do not force the entire membership through a re-consent flow.
  #
  # NOT bumped for the investor-ratings release (2026-08-05), deliberately. The
  # notice gained a whole processing activity, which is why CURRENT_VERSION
  # moved — but the new purpose is opt-in at the point of writing a first
  # rating, it touches no data anyone has already given, and consent to
  # directory_profile still covers directory_profile exactly as before. Dragging
  # the entire membership through a re-consent flow for a purpose most of them
  # will never use would train people to click through consent screens, which
  # costs more than it protects.
  LAST_MATERIAL_CHANGE = "2026-08-03".freeze

  def self.requires_reconsent?(consent)
    return true if consent.nil?

    consent.policy_version < LAST_MATERIAL_CHANGE
  end
end

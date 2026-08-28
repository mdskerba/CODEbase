InertiaRails.configure do |config|
  # Asset versioning: when the Vite build changes, Inertia forces a full reload
  # instead of swapping a page component against stale JavaScript.
  config.version = -> { ViteRuby.digest }

  # Opt in now to the Inertia 4 behaviour so validation errors have a stable
  # shape on the React side from the first form we write.
  config.always_include_errors_hash = true

  # Encrypt the cached page state Inertia keeps in History. Without this, using
  # the Back button after signing out can redisplay the previous member's
  # directory results from history state — on a shared or library machine that
  # is a real disclosure. Paired with InertiaRails.clear_history on logout.
  config.encrypt_history = true
end

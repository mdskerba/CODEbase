# A delivery method that refuses to pretend.
#
# Production mail goes through Scaleway TEM, which is not configured yet. The
# tempting alternative — leave delivery as :test or :file in production — means
# a member requests a sign-in link, sees "check your email", and waits forever
# for something that was never sent. That failure is silent and takes ages to
# diagnose.
#
# So sending without credentials raises, loudly, naming the environment
# variables that would fix it.
class UnconfiguredMailProvider
  class NotConfigured < StandardError; end

  def initialize(_settings = {}); end

  def deliver!(mail)
    raise NotConfigured, <<~MESSAGE.squish
      Refusing to send "#{mail.subject}" — no mail provider is configured.
      Set SCALEWAY_TEM_USERNAME and SCALEWAY_TEM_PASSWORD (see
      config/environments/production.rb). An AVV with the provider is required
      before any personal data goes through it (P0-9).
    MESSAGE
  end
end

ActiveSupport.on_load(:action_mailer) do
  ActionMailer::Base.add_delivery_method :unconfigured_mail_provider, UnconfiguredMailProvider
end

require "rails_helper"

# P0-1 AC 3: "The `hd` claim is verified server-side against the ID token; a
# spoofed `email` claim does not grant access."
#
# This is the single most security-critical unit in the codebase. Everything
# else assumes that if a Person exists, someone proved control of a
# @code.berlin Workspace account. The `email` claim is attacker-controllable in
# the sense that any Google account can set a Gmail address containing
# "code.berlin" — only `hd` states which Workspace actually authenticated.
RSpec.describe Auth::GoogleIdToken do
  let(:client_id) { "1234.apps.googleusercontent.com" }

  def id_info(**overrides)
    {
      "iss" => "https://accounts.google.com",
      "aud" => client_id,
      "sub" => "108000000000000000001",
      "hd" => "code.berlin",
      "email" => "student@code.berlin",
      "email_verified" => true,
      "name" => "Test Student",
      "picture" => "https://lh3.googleusercontent.com/a/photo",
      "exp" => 10.minutes.from_now.to_i
    }.merge(overrides.transform_keys(&:to_s))
  end

  def verify(info = id_info)
    described_class.call(id_info: info, client_id: client_id)
  end

  describe "the happy path" do
    it "accepts a well-formed code.berlin token" do
      result = verify

      expect(result).to be_valid
      expect(result.uid).to eq("108000000000000000001")
      expect(result.email).to eq("student@code.berlin")
      expect(result.hosted_domain).to eq("code.berlin")
      expect(result.full_name).to eq("Test Student")
    end

    it "accepts the bare issuer form Google also uses" do
      expect(verify(id_info("iss" => "accounts.google.com"))).to be_valid
    end
  end

  describe "the hosted domain claim" do
    it "rejects a token with no hd at all — a personal Gmail account" do
      result = verify(id_info.except("hd"))

      expect(result).not_to be_valid
      expect(result.reason).to eq(:wrong_hosted_domain)
    end

    it "rejects a different Workspace domain" do
      expect(verify(id_info("hd" => "example.com")).reason).to eq(:wrong_hosted_domain)
    end

    it "rejects a lookalike domain" do
      [ "code.berlin.evil.com", "notcode.berlin", "code-berlin.com", "CODE.BERLIN.co" ].each do |domain|
        expect(verify(id_info("hd" => domain))).not_to be_valid, "expected #{domain} to be rejected"
      end
    end

    it "accepts the domain regardless of the case Google sends it in" do
      expect(verify(id_info("hd" => "CODE.BERLIN"))).to be_valid
    end

    # The attack this whole class exists to stop.
    it "rejects a personal account whose email merely looks institutional" do
      spoofed = id_info.except("hd").merge("email" => "someone@code.berlin.attacker.com")

      expect(verify(spoofed)).not_to be_valid
    end

    it "rejects a personal account claiming a code.berlin email with no hd" do
      spoofed = id_info.except("hd").merge("email" => "student@code.berlin")

      result = verify(spoofed)

      expect(result).not_to be_valid
      expect(result.reason).to eq(:wrong_hosted_domain)
    end
  end

  describe "the remaining claims" do
    it "rejects an unverified email" do
      expect(verify(id_info("email_verified" => false)).reason).to eq(:email_not_verified)
    end

    it "rejects the string 'false', which is how some payloads encode it" do
      expect(verify(id_info("email_verified" => "false"))).not_to be_valid
    end

    it "rejects a token minted for a different client" do
      expect(verify(id_info("aud" => "9999.apps.googleusercontent.com")).reason).to eq(:wrong_audience)
    end

    it "rejects an unexpected issuer" do
      expect(verify(id_info("iss" => "https://accounts.evil.com")).reason).to eq(:wrong_issuer)
    end

    it "rejects an expired token" do
      expect(verify(id_info("exp" => 5.minutes.ago.to_i)).reason).to eq(:expired)
    end

    it "rejects a token with no subject, since that is the stable identifier" do
      expect(verify(id_info.except("sub")).reason).to eq(:missing_subject)
    end

    it "rejects a blank payload rather than erroring" do
      expect(verify({})).not_to be_valid
      expect(verify(nil)).not_to be_valid
    end
  end

  describe "ordering of checks" do
    it "reports the audience problem first when a token is wrong in several ways" do
      # Audience and issuer say "this token was not minted for us at all", which
      # is a more fundamental failure than which domain it belongs to.
      result = verify(id_info("aud" => "other", "hd" => "example.com"))

      expect(result.reason).to eq(:wrong_audience)
    end
  end
end

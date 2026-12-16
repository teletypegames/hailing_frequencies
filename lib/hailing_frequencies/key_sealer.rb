# frozen_string_literal: true

require "active_support/message_encryptor"
require "active_support/key_generator"

module HailingFrequencies
  # Seals the actors' private keys at rest with an ActiveSupport::MessageEncryptor.
  #
  #   sealer = HailingFrequencies::KeySealer.new(secret)
  #   sealer.open(sealer.seal(pem)) == pem   # => true
  class KeySealer
    # The salt of the key derived from the secret.
    SALT = "hailing_frequencies actor keys"

    # A sealer whose key is derived from the app's +secret_key_base+.
    def self.from_rails = new(Rails.application.secret_key_base)

    # A sealer on +secret+ (a String).
    def initialize(secret)
      key = ActiveSupport::KeyGenerator.new(secret.to_s, iterations: 1000).generate_key(SALT, 32)
      @encryptor = ActiveSupport::MessageEncryptor.new(key)
    end

    # Returns +text+ sealed, a String.
    def seal(text) = @encryptor.encrypt_and_sign(text)

    # Returns the text +sealed+ holds, or +nil+ when it does not open.
    def open(sealed) = @encryptor.decrypt_and_verify(sealed.to_s)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage, ActiveSupport::MessageVerifier::InvalidSignature
    nil
  end
end

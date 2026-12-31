# frozen_string_literal: true

# Be sure to restart your server when you modify this file.

# Parameters kept out of the logs. A symbol matches any parameter with it in its name.
Rails.application.config.filter_parameters += %i(passw email secret token _key crypt salt certificate otp verifier)

# These are common parts of other names, so they only match the whole of one: what a provider sends back when someone
# signs in with it, the signed message in an unsubscribe link, and the subject and body of a private message.
Rails.application.config.filter_parameters += [/\Acode\z/, /\Astate\z/, /\Amessage\z/, /\Asubject\z/, /\Abody\z/]

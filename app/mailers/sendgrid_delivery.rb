# A Mail delivery method that sends through SendGrid's v3 web API with one
# store's own API key (see ApplicationMailer#deliver_through_sendgrid).
#
#   message.delivery_method(SendgridDelivery, api_key: "SG.…", sandbox: false)
#
# In sandbox mode SendGrid checks the request and the key but delivers nothing:
# used for stores whose SendGrid integration is in test mode.
class SendgridDelivery
  ENDPOINT = URI("https://api.sendgrid.com/v3/mail/send").freeze

  class Error < StandardError; end
  # Worth trying again later: rate limited, or SendGrid itself had a problem.
  class TemporaryError < Error; end

  attr_reader :settings

  def initialize(settings)
    @settings = settings
  end

  def deliver!(mail)
    status, body = self.class.post(payload(mail).to_json, settings.fetch(:api_key))
    return if status.between?(200, 299)

    message = "SendGrid refused the email (HTTP #{status}): #{error_details(body)}"
    raise (status == 429 || status >= 500 ? TemporaryError : Error), message
  end

  # The HTTP call on its own, so tests can stub it. Returns [status, body].
  def self.post(json, api_key)
    response = Net::HTTP.start(ENDPOINT.host, ENDPOINT.port, use_ssl: true, open_timeout: 5, read_timeout: 15) do |http|
      http.post(ENDPOINT.path, json, "Authorization" => "Bearer #{api_key}", "Content-Type" => "application/json")
    end
    [ response.code.to_i, response.body ]
  rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => error
    raise TemporaryError, "Couldn't reach SendGrid: #{error.class}: #{error.message}"
  end

  def payload(mail)
    {
      personalizations: [ recipients(mail) ],
      from: address(mail[:from]).first,
      reply_to: address(mail[:reply_to]).first,
      subject: mail.subject,
      content: content(mail),
      attachments: attachments(mail),
      mail_settings: ({ sandbox_mode: { enable: true } } if settings[:sandbox])
    }.compact
  end

  private
    def recipients(mail)
      { to: address(mail[:to]), cc: address(mail[:cc]), bcc: address(mail[:bcc]) }.reject { |_, list| list.empty? }
    end

    # [{ email:, name: }] for a To/From/... header ("Store <a@b.c>, d@e.f").
    def address(field)
      return [] if field.nil?

      field.addrs.map { { email: it.address, name: it.display_name.presence }.compact }
    end

    # SendGrid wants plain text before HTML.
    def content(mail)
      parts = mail.multipart? ? mail.all_parts.reject { it.multipart? || it.attachment? } : [ mail ]
      parts.map { { type: it.mime_type || "text/plain", value: it.decoded } }
           .sort_by { it[:type] == "text/plain" ? 0 : 1 }
    end

    def attachments(mail)
      list = mail.attachments.map do |attachment|
        { content: Base64.strict_encode64(attachment.decoded), filename: attachment.filename,
          type: attachment.mime_type, disposition: attachment.inline? ? "inline" : "attachment",
          content_id: (attachment.cid if attachment.inline?) }.compact
      end
      list.presence
    end

    def error_details(body)
      errors = JSON.parse(body.to_s)["errors"]
      errors.is_a?(Array) ? errors.map { it["message"] }.join("; ") : body.to_s.truncate(200)
    rescue JSON::ParserError
      body.to_s.truncate(200)
    end
end

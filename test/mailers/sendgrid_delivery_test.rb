require "test_helper"

class SendgridDeliveryTest < ActiveSupport::TestCase
  setup do
    @mail = Mail.new do
      from "Paws & Threads <orders@paws.test>"
      reply_to "help@paws.test"
      to "Asha <asha@example.com>"
      subject "Your order"
      html_part { content_type "text/html; charset=UTF-8"; body "<p>Thanks!</p>" }
      text_part { body "Thanks!" }
    end
  end

  test "builds SendGrid's request from the email" do
    payload = SendgridDelivery.new(api_key: "SG.key").payload(@mail)

    assert_equal [ { to: [ { email: "asha@example.com", name: "Asha" } ] } ], payload[:personalizations]
    assert_equal({ email: "orders@paws.test", name: "Paws & Threads" }, payload[:from])
    assert_equal({ email: "help@paws.test" }, payload[:reply_to])
    assert_equal "Your order", payload[:subject]
    assert_equal %w[text/plain text/html], payload[:content].pluck(:type), "plain text must come first"
    assert_equal "<p>Thanks!</p>", payload[:content].last[:value]
    assert_nil payload[:mail_settings]
    assert_nil payload[:attachments]
  end

  test "sandbox mode for stores in test mode" do
    payload = SendgridDelivery.new(api_key: "SG.key", sandbox: true).payload(@mail)
    assert_equal({ sandbox_mode: { enable: true } }, payload[:mail_settings])
  end

  test "attachments are sent base64-encoded" do
    @mail.attachments["invoice.txt"] = "Total: 100"
    attachment = SendgridDelivery.new(api_key: "SG.key").payload(@mail)[:attachments].sole

    assert_equal "invoice.txt", attachment[:filename]
    assert_equal "Total: 100", Base64.decode64(attachment[:content])
  end

  test "posts with the store's key" do
    sent = nil
    stubbing(SendgridDelivery, :post, ->(json, key) { sent = [ JSON.parse(json), key ]; [ 202, "" ] }) do
      SendgridDelivery.new(api_key: "SG.store-key").deliver!(@mail)
    end

    assert_equal "SG.store-key", sent.last
    assert_equal "Your order", sent.first["subject"]
  end

  test "a refused email raises with SendGrid's reason" do
    body = { errors: [ { message: "The provided authorization grant is invalid, expired, or revoked" } ] }.to_json
    stubbing(SendgridDelivery, :post, [ 401, body ]) do
      error = assert_raises(SendgridDelivery::Error) { SendgridDelivery.new(api_key: "SG.bad").deliver!(@mail) }
      assert_not_kind_of SendgridDelivery::TemporaryError, error
      assert_match "HTTP 401", error.message
      assert_match "authorization grant is invalid", error.message
    end
  end

  test "rate limits and outages are temporary, so the job retries" do
    [ 429, 500, 503 ].each do |status|
      stubbing(SendgridDelivery, :post, [ status, "busy" ]) do
        assert_raises(SendgridDelivery::TemporaryError) { SendgridDelivery.new(api_key: "SG.key").deliver!(@mail) }
      end
    end
  end

  test "network failures are temporary" do
    stubbing(Net::HTTP, :start, ->(*, **) { raise Errno::ECONNREFUSED }) do
      assert_raises(SendgridDelivery::TemporaryError) { SendgridDelivery.post("{}", "SG.key") }
    end
  end
end

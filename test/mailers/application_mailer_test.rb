require "test_helper"

class ApplicationMailerTest < ActionMailer::TestCase
  setup do
    @tenant = platform.add_tenant(
      slug: "paws-threads", name: "Paws & Threads",
      integrations: { "sendgrid" => { "settings" => { "from_email" => "orders@paws.test" },
                                      "secrets" => { "api_key" => "SG.paws-key" }, "test_mode" => false } }
    )
  end

  test "sent as the store, with replies to its support email" do
    StoreSetting.create!(support_email: "help@paws.test")
    mail = Current.set(tenant: @tenant) { PasswordsMailer.reset(users(:one)).message }

    assert_equal "Paws & Threads <orders@paws.test>", mail[:from].to_s
    assert_equal [ "help@paws.test" ], mail.reply_to
  end

  test "no reply-to without a support email" do
    mail = Current.set(tenant: @tenant) { PasswordsMailer.reset(users(:one)).message }
    assert_nil mail.reply_to
  end

  test "goes out through the store's SendGrid account when sending is on" do
    with_sendgrid_delivery do
      mail = Current.set(tenant: @tenant) { PasswordsMailer.reset(users(:one)).message }

      assert_kind_of SendgridDelivery, mail.delivery_method
      assert_equal "SG.paws-key", mail.delivery_method.settings[:api_key]
      assert_not mail.delivery_method.settings[:sandbox]
    end
  end

  test "stores in test mode use SendGrid's sandbox" do
    tenant = platform.add_tenant(slug: "sandboxed", integrations: {
      "sendgrid" => { "settings" => { "from_email" => "a@b.test" }, "secrets" => { "api_key" => "SG.k" }, "test_mode" => true }
    })
    with_sendgrid_delivery do
      mail = Current.set(tenant: tenant) { PasswordsMailer.reset(users(:one)).message }
      assert mail.delivery_method.settings[:sandbox]
    end
  end

  test "stores without SendGrid, and sending switched off, use the default delivery method" do
    with_sendgrid_delivery do
      mail = Current.set(tenant: platform.tenant("test-store")) { PasswordsMailer.reset(users(:one)).message }
      assert_not_kind_of SendgridDelivery, mail.delivery_method
    end

    mail = Current.set(tenant: @tenant) { PasswordsMailer.reset(users(:one)).message }
    assert_not_kind_of SendgridDelivery, mail.delivery_method
  end

  test "delivering hands the email to SendGrid" do
    sent = nil
    with_sendgrid_delivery do
      stubbing(SendgridDelivery, :post, ->(json, key) { sent = [ JSON.parse(json), key ]; [ 202, "" ] }) do
        Current.set(tenant: @tenant) { PasswordsMailer.reset(users(:one)).deliver_now }
      end
    end

    assert_equal "SG.paws-key", sent.last
    assert_equal [ { "email" => users(:one).email_address } ], sent.first.dig("personalizations", 0, "to")
  end

  private
    def with_sendgrid_delivery
      Rails.configuration.x.sendgrid_delivery = true
      yield
    ensure
      Rails.configuration.x.sendgrid_delivery = nil
    end
end

require "test_helper"

class TenantAwareJobTest < ActiveJob::TestCase
  setup do
    @tenant = platform.add_tenant(
      slug: "paws-threads", name: "Paws & Threads", hostnames: %w[shop.paws.test paws-threads.localhost],
      integrations: { "sendgrid" => { "settings" => { "from_email" => "orders@paws.test" }, "secrets" => { "api_key" => "SG.x" } } }
    )
  end

  test "emails sent later remember the store: sender, name and links use the tenant" do
    Current.set(tenant: @tenant) { PasswordsMailer.reset(users(:one)).deliver_later }
    assert_enqueued_with job: TenantMailDeliveryJob

    Current.reset
    perform_enqueued_jobs

    mail = ActionMailer::Base.deliveries.last
    assert_equal [ "orders@paws.test" ], mail.from
    assert_match %r{http://shop\.paws\.test/passwords/}, mail.body.encoded
  end

  test "a job runs with its tenant set" do
    seen = nil
    job = Class.new(ApplicationJob) { define_method(:perform) { seen = Current.tenant&.slug } }
    stub_const_job("ProbeJob", job) do
      Current.set(tenant: @tenant) { ProbeJob.perform_later }
      Current.reset
      perform_enqueued_jobs
    end

    assert_equal "paws-threads", seen
  end

  test "jobs for a store that has closed since are dropped" do
    ran = false
    job = Class.new(ApplicationJob) { define_method(:perform) { ran = true } }
    stub_const_job("ProbeJob", job) do
      Current.set(tenant: @tenant) { ProbeJob.perform_later }
      platform.add_tenant(slug: "paws-threads", status: "suspended")
      Current.reset
      perform_enqueued_jobs
    end

    assert_not ran
  end

  test "jobs enqueued outside a store run without one" do
    Current.reset
    PasswordsMailer.reset(users(:one)).deliver_later
    perform_enqueued_jobs

    assert_equal [ ApplicationMailer::FALLBACK_FROM ], ActionMailer::Base.deliveries.last.from
  end

  private
    # Active Job needs a named class to serialize
    def stub_const_job(name, job)
      Object.const_set(name, job)
      yield
    ensure
      Object.send(:remove_const, name)
    end
end

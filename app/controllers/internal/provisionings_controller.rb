require "open3"

module Internal
  # Called by the platform console when staff set up a new store:
  #
  #   POST /internal/tenants/:slug/provision
  #   Authorization: Bearer <STORE_PROVISIONING_TOKEN>
  #
  # Runs `bin/rails tenants:provision[slug]` in a child process (see
  # TenantProvisioner for why) and answers with what it did. Safe to repeat.
  class ProvisioningsController < ActionController::API
    include ActionController::HttpAuthentication::Token::ControllerMethods

    TIMEOUT = 120 # seconds
    SLUG_FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

    # Runs the rake task; returns [success, output]. Replaced in tests.
    class_attribute :runner, default: ->(slug) {
      Open3.popen2e("bin/rails", "tenants:provision[#{slug}]", chdir: Rails.root.to_s) do |stdin, output, wait|
        stdin.close
        reader = Thread.new { output.read }
        unless wait.join(TIMEOUT)
          Process.kill("TERM", wait.pid)
          return [ false, "timed out after #{TIMEOUT}s" ]
        end
        [ wait.value.success?, reader.value ]
      end
    }

    before_action :authenticate_platform

    def create
      slug = params[:slug].to_s
      return render(json: { error: "Invalid slug" }, status: :unprocessable_entity) unless slug.match?(SLUG_FORMAT)

      success, output = runner.call(slug)
      result = output.to_s.lines.reverse.find { it.start_with?("PROVISIONED ") }

      if success && result
        render json: { slug: slug, steps: JSON.parse(result.delete_prefix("PROVISIONED ")) }
      else
        Rails.logger.error("[provisioning] #{slug} failed: #{output}")
        render json: { error: failure_message(output) }, status: :unprocessable_entity
      end
    end

    private
      def authenticate_platform
        expected = Rails.configuration.x.provisioning_token
        return render(json: { error: "Provisioning is not configured" }, status: :service_unavailable) if expected.blank?

        authenticate_or_request_with_http_token("store") do |token, _options|
          ActiveSupport::SecurityUtils.secure_compare(token, expected)
        end
      end

      # The most useful line of a failed run, e.g. the exception message.
      def failure_message(output)
        lines = output.to_s.lines.map(&:strip).reject(&:empty?)
        useful = lines.find { it.match?(/\b[A-Z]\w*(::\w+)*(Error|Exception|Invalid|Privilege)\b|No tenant|is archived/) }
        (useful || lines.reject { it.start_with?("rails aborted") }.last || "Provisioning failed").truncate(300)
      end
  end
end

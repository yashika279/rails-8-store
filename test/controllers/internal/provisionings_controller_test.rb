require "test_helper"

class Internal::ProvisioningsControllerTest < ActionDispatch::IntegrationTest
  TOKEN = "test-provisioning-token"

  setup do
    @calls = []
    @original_runner = Internal::ProvisioningsController.runner
    Internal::ProvisioningsController.runner = ->(slug) {
      @calls << slug
      [ true, "Created database\nPROVISIONED {\"database\":\"created\",\"owner\":\"created\"}\n" ]
    }
    Rails.configuration.x.provisioning_token = TOKEN
  end

  teardown do
    Internal::ProvisioningsController.runner = @original_runner
    Rails.configuration.x.provisioning_token = nil
  end

  def provision(slug, token: TOKEN)
    post internal_tenant_provision_path(slug), headers: { "Authorization" => "Bearer #{token}" }
  end

  test "runs provisioning for the tenant and reports the steps" do
    provision "paws-threads"

    assert_response :success
    assert_equal [ "paws-threads" ], @calls
    assert_equal({ "slug" => "paws-threads", "steps" => { "database" => "created", "owner" => "created" } }, response.parsed_body)
  end

  test "needs the shared token" do
    [ "wrong", "" ].each do |token|
      provision "paws-threads", token: token
      assert_response :unauthorized
    end
    post internal_tenant_provision_path("paws-threads")
    assert_response :unauthorized
    assert_empty @calls
  end

  test "refuses to run when no token is configured" do
    Rails.configuration.x.provisioning_token = nil
    provision "paws-threads", token: ""
    assert_response :service_unavailable
    assert_empty @calls
  end

  test "rejects slugs that aren't slugs, so nothing odd reaches the command line" do
    provision "paws],other[x"
    assert_response :unprocessable_entity
    assert_empty @calls
  end

  test "a failed run is reported with its error" do
    Internal::ProvisioningsController.runner = ->(_slug) { [ false, "rails aborted!\nPG::InsufficientPrivilege: permission denied to create database\n" ] }

    provision "paws-threads"

    assert_response :unprocessable_entity
    assert_match "permission denied to create database", response.parsed_body["error"]
  end
end

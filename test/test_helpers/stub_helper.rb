# A minimal stand-in for Minitest's `stub` (not bundled with Minitest 6):
# replaces a class method for the duration of the block.
#
#   stubbing(SendgridDelivery, :post, [ 202, "" ]) { ... }           # returns a value
#   stubbing(SendgridDelivery, :post, ->(json, key) { ... }) { ... } # or runs a lambda
module StubHelper
  def stubbing(object, method_name, result)
    original = object.singleton_class.instance_method(method_name) if object.singleton_class.method_defined?(method_name)
    object.singleton_class.define_method(method_name) { |*args, **kwargs, &block| result.respond_to?(:call) ? result.call(*args, **kwargs, &block) : result }
    yield
  ensure
    object.singleton_class.remove_method(method_name)
    object.singleton_class.define_method(method_name, original) if original && !object.singleton_class.method_defined?(method_name)
  end
end

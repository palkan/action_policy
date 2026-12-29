# frozen_string_literal: true

require "action_policy/version"

module ActionPolicy # :nodoc:
  using RubyNext

  # Include the gem's major and minor versions and the cache key format version.
  CACHE_NAMESPACE = "acp:#{ActionPolicy::VERSION.split(".").take(2).join(".")}:v2"

  require "action_policy/ext/policy_cache_key"

  using ActionPolicy::Ext::PolicyCacheKey

  module Policy
    # Provides long-lived cache through ActionPolicy.cache_store.
    #
    # NOTE: if cache_store is nil then we silently skip all the caching.
    module Cache
      class << self
        def included(base)
          base.extend ClassMethods
        end
      end

      def cache_namespace() = ActionPolicy::CACHE_NAMESPACE

      def cache_key(*parts)
        [cache_namespace, *parts].map do |part|
          key = part._policy_cache_key
          return nil if key.nil?

          key
        end.join("/")
      end

      def rule_cache_key(rule)
        context_key = context_cache_key
        return if context_key.nil?

        cache_key(
          context_key,
          record,
          self.class,
          rule
        )
      end

      def context_cache_key
        authorization_context.map do |_, value|
          key = value._policy_cache_key
          return nil if key.nil?

          key
        end.join("/")
      end

      def apply_with_cache(rule)
        options = self.class.cached_rules.fetch(rule)
        key = rule_cache_key(rule)
        return yield if key.nil?

        ActionPolicy.cache_store.then do |store|
          result = store.read(key)
          unless result.nil?
            result.cached!
            next result
          end
          yield.tap do |result|
            store.write(key, result, options)
          end
        end
      end

      def apply_r(rule)
        return super if ActionPolicy.cache_store.nil? ||
          !self.class.cached_rules.key?(rule)

        apply_with_cache(rule) { super }
      end

      def cache(*parts, **options)
        key = cache_key(*parts)
        return yield if key.nil?

        ActionPolicy.cache_store.then do |store|
          res = store.read(key)
          next res unless res.nil?
          res = yield
          store.write(key, res, options)
          res
        end
      end

      module ClassMethods # :nodoc:
        def cache(*rules, **options)
          rules.each do |rule|
            cached_rules[rule] = options
          end
        end

        def cached_rules
          return @cached_rules if instance_variable_defined?(:@cached_rules)

          @cached_rules = if superclass.respond_to?(:cached_rules)
            superclass.cached_rules.dup
          else
            {}
          end
        end
      end
    end
  end
end

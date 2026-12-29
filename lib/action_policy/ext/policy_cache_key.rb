# frozen_string_literal: true

module ActionPolicy
  module Ext
    # Adds #_policy_cache_key method to Object,
    # which returns nil when an object opts out of long-lived caching.
    # Only local memoization can fall back to #object_id.
    #
    # For other core classes returns string representation.
    #
    # Raises ArgumentError otherwise.
    module PolicyCacheKey # :nodoc: all
      refine Object do
        def _policy_cache_key(use_object_id: false)
          key = if respond_to?(:policy_cache_key)
            policy_cache_key
          elsif respond_to?(:cache_key_with_version)
            cache_key_with_version
          elsif respond_to?(:cache_key)
            cache_key
          elsif !use_object_id
            raise ArgumentError, "object is not cacheable"
          end

          return object_id.to_s if key.nil? && use_object_id

          key
        end
      end

      refine NilClass do
        def _policy_cache_key(*) = ""
      end

      refine TrueClass do
        def _policy_cache_key(*) = "t"
      end

      refine FalseClass do
        def _policy_cache_key(*) = "f"
      end

      refine String do
        def _policy_cache_key(*) = self
      end

      refine Symbol do
        def _policy_cache_key(*) = to_s
      end

      if RUBY_PLATFORM.match?(/java/i)
        refine Integer do
          def _policy_cache_key(*) = to_s
        end

        refine Float do
          def _policy_cache_key(*) = to_s
        end
      else
        refine Numeric do
          def _policy_cache_key(*) = to_s
        end
      end

      refine Time do
        def _policy_cache_key(*) = to_s
      end

      refine Module do
        def _policy_cache_key(*) = name
      end
    end
  end
end

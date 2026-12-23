# frozen_string_literal: true

require "base64"

module Kiba
  module Extend
    module Transforms
      module Fingerprint
        # Decodes a fingerprint string and expands it into its source fields
        # @since 2.7.1.65
        #
        # See {Kiba::Extend::Transforms::Fingerprint::Add} for how the :fp field
        #   in the examples below was derived.
        # @example With defaults
        #   # Used in pipeline as:
        #   # transform Fingerprint::Decode,
        #   #   fingerprint: :fp,
        #   #   source_fields: %i[b c d e],
        #   #   delim: ";;;"
        #   xform = Fingerprint::Decode.new(
        #     fingerprint: :fp, source_fields: %i[b c d e], delim: ";;;"
        #   )
        #   input = [
        #     {a: "ant", b: "bee", c: nil, d: "deer", e: "",
        #      fp: "YmVlOzs7bmlsOzs7ZGVlcjs7O2VtcHR5"}
        #   ]
        #   result = Kiba::StreamingRunner.transform_stream(input, xform)
        #     .map { |row| row }
        #   expected = [
        #     {a: "ant", b: "bee", c: nil, d: "deer", e: "",
        #      fp: "YmVlOzs7bmlsOzs7ZGVlcjs7O2VtcHR5",
        #      fp_b: "bee", fp_c: nil, fp_d: "deer", fp_e: ""}
        #   ]
        #   expect(result).to eq(expected)
        # @example With delete_fp == true and prefix == nil
        #   # Used in pipeline as:
        #   # transform Fingerprint::Decode,
        #   #   fingerprint: :fp,
        #   #   source_fields: %i[b c d e],
        #   #   delim: ";;;",
        #   #   prefix: nil,
        #   #   delete_fp: true
        #   xform = Fingerprint::Decode.new(
        #     fingerprint: :fp, source_fields: %i[b c d e], delim: ";;;",
        #     prefix: nil, delete_fp: true
        #   )
        #   input = [
        #     {fp: "YmVlOzs7bmlsOzs7ZGVlcjs7O2VtcHR5"}
        #   ]
        #   result = Kiba::StreamingRunner.transform_stream(input, xform)
        #     .map { |row| row }
        #   expected = [
        #     {b: "bee", c: nil, d: "deer", e: ""}
        #   ]
        #   expect(result).to eq(expected)
        # @note Some edge case tests focused on the technical implementation
        #   remain in a separate spec file for this transform.
        class Decode
          # @param fingerprint [Symbol] the name of the field containing
          #   fingerprint values
          # @param source_fields [Array<Symbol>] names of fields used to
          #   generate the fingerprint
          # @param delim [String] used to join/split fields before hashing/after
          #   decoding. The default value is U+241F / E2 90 9F / Symbol for Unit
          #   Separator.
          # @param prefix [String] added to the names of the decoded fields
          #   added to rows
          # @param delete_fp [Boolean] whether to delete the given fingerprint
          #   field
          def initialize(fingerprint:, source_fields:, delim: "␟", prefix: "fp",
            delete_fp: false)
            @fingerprint = fingerprint
            @source_fields = source_fields
            @delim = delim
            @prefix = prefix
            @delete = delete_fp
            @num_fields = source_fields.length
            @target_fields = source_fields.map do |field|
              prefix ? :"#{prefix}_#{field}" : field
            end
            @row_ct = 0
          end

          # @param row [Hash{ Symbol => String, nil }]
          def process(row)
            @row_ct += 1
            target_fields.each { |field| row[field] = nil }

            fpval = row.fetch(fingerprint, nil)
            row.delete(fingerprint) if delete
            return row if fpval.blank?

            decoded = decode(fpval)
            parts = split(decoded)
            reconstituted = reconstitute(parts)
            check_length(reconstituted)

            target_fields.each_with_index do |target, idx|
              row[target] = reconstituted[idx]
            end
            row
          end

          private

          attr_reader :fingerprint, :source_fields, :delim, :prefix, :delete,
            :num_fields, :target_fields

          def decode(fp)
            Base64.strict_decode64(fp)
              .force_encoding("UTF-8")
          end

          def split(decoded)
            decoded.split(delim)
          end

          def reconstitute(parts)
            parts.map { |val| (val == "nil") ? nil : val }
              .map { |val| (val == "empty") ? "" : val }
          end

          # @param fieldvals [Array<String>]
          def check_length(fieldvals)
            result_length = fieldvals.length
            return if result_length == num_fields

            msg = " ROW #{@row_ct}: Expected #{num_fields} fields from "\
              "decoded fingerprint. Got #{result_length}"
            warn(Kiba::Extend.warn(msg))
          end

          def safe_decoded_value(val)
            return val if val.blank?

            val.force_encoding("UTF-8")
          end
        end
      end
    end
  end
end

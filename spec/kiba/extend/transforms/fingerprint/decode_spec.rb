# frozen_string_literal: true

require "spec_helper"

RSpec.describe Kiba::Extend::Transforms::Fingerprint::Decode do
  subject(:xform) { described_class.new(**params) }

  let(:result) do
    Kiba::StreamingRunner.transform_stream(input, xform)
      .map { |row| row }
  end

  context "with field value containing the delimiter" do
    let(:params) do
      {
        fingerprint: :fp,
        source_fields: %i[b c d e],
        delim: ";;;",
        prefix: "fp",
        delete_fp: true
      }
    end
    let(:input) do
      [
        {a: "ant", b: "be;;;e", c: nil, d: "deer", e: "",
         fp: "YmU7OztlOzs7bmlsOzs7ZGVlcjs7O2VtcHR5"}
      ]
    end
    let(:expected) do
      [
        {a: "ant", b: "be;;;e", c: nil, d: "deer", e: "",
         fp_b: "be", fp_c: "e", fp_d: nil, fp_e: "deer"}
      ]
    end

    it "transforms as expected" do
      expect(result).to eq(expected)
    end
  end

  context "with field value containing non-ASCII characters" do
    let(:params) do
      {
        fingerprint: :fp,
        source_fields: %i[b c d],
        delim: ";;;",
        prefix: "fp",
        delete_fp: true
      }
    end
    let(:input) do
      [
        {fp: "YTs7O0hhZ3N0csO2bTs7O25pbA=="}
      ]
    end
    let(:expected) do
      [
        {fp_b: "a", fp_c: "Hagström", fp_d: nil}
      ]
    end

    it "transforms as expected" do
      expect(result).to eq(expected)
    end
  end
end

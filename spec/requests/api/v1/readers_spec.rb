require "rails_helper"

RSpec.describe "Readers API (FR-9)" do
  describe "POST /api/v1/readers" do
    let(:attributes) do
      { card_number: "004211", full_name: "Ada Lovelace", email: "Ada@Example.com", time_zone: "Europe/Warsaw" }
    end

    it "AC-9.1 registers a reader" do
      json_post "/api/v1/readers", { reader: attributes }

      expect(response).to have_http_status(:created)
      assert_response_schema_confirm(201)
      expect(json["data"]).to eq("card_number" => "004211", "full_name" => "Ada Lovelace",
                                 "email" => "ada@example.com", "time_zone" => "Europe/Warsaw")
      expect(response.headers["Location"]).to end_with("/api/v1/readers/004211")
    end

    it "AC-9.1b generates a card number when none is given (OQ-03b)" do
      json_post "/api/v1/readers", { reader: attributes.except(:card_number) }

      assert_response_schema_confirm(201)
      expect(json["data"]["card_number"]).to eq("000001")
    end

    it "AC-9.1d stores an IANA alias as its canonical name (OQ-08d)" do
      json_post "/api/v1/readers", { reader: attributes.merge(time_zone: "US/Eastern") }

      assert_response_schema_confirm(201)
      expect(json["data"]["time_zone"]).to eq("America/New_York")
    end

    [ :missing, nil, "" ].each do |tz|
      it "AC-9.1c uses the system time zone when time_zone is #{tz.inspect} (OQ-08a)" do
        body = tz == :missing ? attributes.except(:time_zone) : attributes.merge(time_zone: tz)
        json_post "/api/v1/readers", { reader: body }

        assert_response_schema_confirm(201)
        expect(json["data"]["time_zone"]).to eq("Etc/UTC")
      end
    end

    it "AC-9.2 rejects a duplicate card number" do
      create(:reader, card_number: "004211")
      json_post "/api/v1/readers", { reader: attributes }

      expect(response).to have_http_status(:unprocessable_content)
      assert_response_schema_confirm(422)
      expect(json["errors"]).to eq("card_number" => [ "has already been taken" ])
    end

    it "AC-9.2 rejects a duplicate email regardless of case" do
      create(:reader, email: "ada@example.com")
      json_post "/api/v1/readers", { reader: attributes }

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("email" => [ "has already been taken" ])
    end

    it "AC-9.3 rejects an invalid email, time zone and card number" do
      json_post "/api/v1/readers", { reader: attributes.merge(email: "nope", time_zone: "Mars/Base", card_number: "42") }

      expect(response).to have_http_status(:unprocessable_content)
      assert_response_schema_confirm(422)
      expect(json["errors"].keys).to contain_exactly("email", "time_zone", "card_number")
    end
  end

  describe "GET /api/v1/readers" do
    it "AC-9.4 lists readers, paginated, ordered by card number" do
      create(:reader, card_number: "000002")
      create(:reader, card_number: "000001")

      get "/api/v1/readers", params: { per_page: 1 }

      expect(response).to have_http_status(:ok)
      assert_response_schema_confirm(200)
      expect(json["data"].pluck("card_number")).to eq([ "000001" ])
      expect(json["meta"]).to eq("page" => 1, "per_page" => 1, "total" => 2)
    end
  end

  describe "GET /api/v1/readers/:card_number" do
    it "AC-9.4 shows a reader" do
      create(:reader, card_number: "004211", time_zone: "Asia/Tokyo")
      get "/api/v1/readers/004211"

      assert_response_schema_confirm(200)
      expect(json["data"]).to include("card_number" => "004211", "time_zone" => "Asia/Tokyo")
    end

    it "AC-9.4 returns 404 for an unknown card number" do
      get "/api/v1/readers/999999"

      expect(response).to have_http_status(:not_found)
      assert_response_schema_confirm(404)
    end
  end
end

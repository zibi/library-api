require "rails_helper"

RSpec.describe "PATCH /api/v1/books/:serial_number/status (FR-5)" do
  # 13:00 UTC = 14:00 in Warsaw, the same calendar day.
  let(:now) { Time.utc(2026, 12, 17, 13, 0) }
  let(:reader) { create(:reader, card_number: "004211", time_zone: "Europe/Warsaw") }
  let!(:book) { create(:book, serial_number: "000100") }
  let(:path) { "/api/v1/books/000100/status" }

  around { |example| travel_to(now) { example.run } }

  def borrow(**extra)
    json_patch path, { status: "borrowed", card_number: reader.card_number }.merge(extra)
  end

  def give_back(**extra)
    json_patch path, { status: "available" }.merge(extra)
  end

  describe "borrowing" do
    it "AC-5.1/5.2 creates a loan starting now, due in 30 reader-local days" do
      borrow

      expect(response).to have_http_status(:ok)
      assert_response_schema_confirm(200)
      expect(json["data"]).to include("status" => "borrowed", "due_on" => "2027-01-16")
      expect(json["data"]["current_loan"]).to include(
        "borrowed_at" => "2026-12-17T13:00:00.000Z", "returned_at" => nil,
        "reader" => include("card_number" => "004211")
      )
      expect(book.loans.count).to eq(1)
    end

    it "AC-5.2 computes the due date from the reader's local day" do
      auckland = create(:reader, time_zone: "Pacific/Auckland") # already 2026-12-18 there
      json_patch path, { status: "borrowed", card_number: auckland.card_number }

      expect(json["data"]["due_on"]).to eq("2027-01-17")
    end

    it "AC-5.2 uses midnight in the reader's time zone for borrowed_on" do
      borrow(borrowed_on: "2026-12-10")

      expect(response).to have_http_status(:ok)
      expect(json["data"]["current_loan"]["borrowed_at"]).to eq("2026-12-09T23:00:00.000Z")
      expect(json["data"]["due_on"]).to eq("2027-01-09")
    end

    it "AC-5.6d treats borrowed_on: null as not provided" do
      borrow(borrowed_on: nil)

      expect(response).to have_http_status(:ok)
      expect(json["data"]["current_loan"]["borrowed_at"]).to eq("2026-12-17T13:00:00.000Z")
    end

    it "AC-5.4 rejects borrowing a book already borrowed by another reader" do
      create(:loan, book:)
      borrow

      expect(response).to have_http_status(:conflict)
      assert_response_schema_confirm(409)
      expect(book.loans.count).to eq(1)
    end

    it "AC-5.4 rejects borrowing a book already borrowed by the same reader" do
      create(:loan, book:, reader:)
      borrow

      expect(response).to have_http_status(:conflict)
    end

    it "AC-5.5 rejects an unknown card number" do
      json_patch path, { status: "borrowed", card_number: "999999" }

      expect(response).to have_http_status(:unprocessable_content)
      assert_response_schema_confirm(422)
      expect(json["errors"]).to eq("card_number" => [ "does not match any reader" ])
    end

    it "AC-5.6d rejects a missing card number" do
      json_patch path, { status: "borrowed" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("card_number" => [ "is required" ])
    end

    it "AC-5.8 lets one reader borrow several books" do
      other = create(:book)
      create(:loan, book: other, reader:)
      borrow

      expect(response).to have_http_status(:ok)
    end
  end

  describe "returning" do
    let!(:loan) { create(:loan, book:, reader:, borrowed_at: Time.utc(2026, 12, 1, 9)) }

    it "AC-5.3 closes the active loan now" do
      give_back

      expect(response).to have_http_status(:ok)
      assert_response_schema_confirm(200)
      expect(json["data"]).to include("status" => "available", "current_loan" => nil, "due_on" => nil)
      expect(json["data"]["loans"].first["returned_at"]).to eq("2026-12-17T13:00:00.000Z")
      expect(loan.reload.returned_at).to eq(now)
    end

    it "AC-5.3 uses midnight in the loan's reader's time zone for returned_on" do
      give_back(returned_on: "2026-12-15")

      expect(response).to have_http_status(:ok)
      expect(loan.reload.returned_at).to eq(Time.utc(2026, 12, 14, 23, 0))
    end

    it "AC-5.4 rejects returning a book that is not borrowed" do
      loan.update!(returned_at: now)
      give_back

      expect(response).to have_http_status(:conflict)
      assert_response_schema_confirm(409)
    end
  end

  describe "invalid dates (AC-5.6, OQ-07a/c)" do
    [ "2026-13-45", "2026-02-30", "yesterday", "2026-12-01T10:00:00Z", "", 20261201, "17.12.2026" ].each do |bad|
      it "rejects borrowed_on #{bad.inspect}" do
        borrow(borrowed_on: bad)

        expect(response).to have_http_status(:unprocessable_content)
        assert_response_schema_confirm(422)
        expect(json["errors"]).to eq("borrowed_on" => [ "must be a date in YYYY-MM-DD format" ])
        expect(book.loans.count).to eq(0)
      end
    end

    it "rejects an invalid returned_on" do
      create(:loan, book:, reader:)
      give_back(returned_on: "2026-12-32")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("returned_on" => [ "must be a date in YYYY-MM-DD format" ])
    end
  end

  describe "date rules (AC-5.6b, OQ-07b)" do
    it "rejects a borrow date in the future of the reader's local day" do
      borrow(borrowed_on: "2026-12-18")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("borrowed_on" => [ "must not be in the future" ])
    end

    it "accepts the reader's local today even when it is already tomorrow in UTC" do
      travel_to(Time.utc(2026, 12, 17, 23, 30)) # 00:30 on 2026-12-18 in Warsaw
      borrow(borrowed_on: "2026-12-18")

      expect(response).to have_http_status(:ok)
      expect(json["data"]["current_loan"]["borrowed_at"]).to eq("2026-12-17T23:00:00.000Z")
    end

    it "rejects a return date in the future" do
      create(:loan, book:, reader:)
      give_back(returned_on: "2026-12-18")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("returned_on" => [ "must not be in the future" ])
    end

    it "rejects a return dated before the borrow day" do
      create(:loan, book:, reader:, borrowed_at: Time.utc(2026, 12, 10, 9))
      give_back(returned_on: "2026-12-09")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("returned_on" => [ "must not be earlier than the borrow date (2026-12-10)" ])
    end

    it "rejects a backdated borrow overlapping an earlier loan" do
      create(:loan, book:, borrowed_at: Time.utc(2026, 12, 1, 9), returned_at: Time.utc(2026, 12, 12, 9))
      borrow(borrowed_on: "2026-12-05")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("borrowed_on" => [ "overlaps an earlier loan of this book (returned on 2026-12-12)" ])
    end

    it "accepts a backdated borrow after the previous return" do
      create(:loan, book:, borrowed_at: Time.utc(2026, 12, 1, 9), returned_at: Time.utc(2026, 12, 3, 9))
      borrow(borrowed_on: "2026-12-05")

      expect(response).to have_http_status(:ok)
    end
  end

  describe "same-day dates (AC-5.6c, OQ-07d option A)" do
    it "records a return dated on the borrow day at the borrow time" do
      loan = create(:loan, book:, reader:, borrowed_at: Time.utc(2026, 12, 17, 12, 30)) # 13:30 in Warsaw
      give_back(returned_on: "2026-12-17")

      expect(response).to have_http_status(:ok)
      expect(loan.reload.returned_at).to eq(loan.borrowed_at)
    end

    it "records a borrow dated on the previous return day at that return time" do
      previous = create(:loan, book:, borrowed_at: Time.utc(2026, 12, 1, 9), returned_at: Time.utc(2026, 12, 17, 9))
      borrow(borrowed_on: "2026-12-17")

      expect(response).to have_http_status(:ok)
      expect(book.reload.active_loan.borrowed_at).to eq(previous.returned_at)
      expect(json["data"]["due_on"]).to eq("2027-01-16")
    end
  end

  describe "request shape (AC-5.6d)" do
    [ {}, { status: "lost" } ].each do |body|
      it "rejects status #{body[:status].inspect}" do
        json_patch path, body

        expect(response).to have_http_status(:unprocessable_content)
        assert_response_schema_confirm(422)
        expect(json["errors"]).to eq("status" => [ "must be one of: borrowed, available" ])
      end
    end

    it "rejects a field that does not belong to the status" do
      borrow(returned_on: "2026-12-10")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to eq("returned_on" => [ "is not allowed when status is borrowed" ])
    end
  end

  describe "unknown books (AC-5.5)" do
    it "returns 404 for an unknown serial number" do
      json_patch "/api/v1/books/999999/status", { status: "available" }

      expect(response).to have_http_status(:not_found)
      assert_response_schema_confirm(404)
    end

    it "returns 404 for a deleted book" do
      create(:book, :deleted, serial_number: "000101")
      json_patch "/api/v1/books/000101/status", { status: "borrowed", card_number: reader.card_number }

      expect(response).to have_http_status(:not_found)
    end
  end
end

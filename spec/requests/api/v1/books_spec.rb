require "rails_helper"

RSpec.describe "Books API" do
  describe "POST /api/v1/books (FR-1)" do
    it "AC-1.1 creates a book with the given serial number" do
      json_post "/api/v1/books", { book: { serial_number: "000123", title: "Dune", author: "Frank Herbert" } }

      expect(response).to have_http_status(:created)
      assert_response_schema_confirm(201)
      expect(json["data"]).to include("serial_number" => "000123", "title" => "Dune", "author" => "Frank Herbert",
                                      "status" => "available", "due_on" => nil)
      expect(response.headers["Location"]).to end_with("/api/v1/books/000123")
    end

    it "AC-1.2 generates a serial number when none is given" do
      json_post "/api/v1/books", { book: { title: "Dune", author: "Frank Herbert" } }

      expect(response).to have_http_status(:created)
      assert_response_schema_confirm(201)
      expect(json["data"]["serial_number"]).to eq("000001")
    end

    it "AC-1.3 rejects a serial number already used, even by a deleted book (OQ-23)" do
      create(:book, :deleted, serial_number: "000123")
      json_post "/api/v1/books", { book: { serial_number: "000123", title: "Dune", author: "Frank Herbert" } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_response_schema_confirm(422)
      expect(json["errors"]).to eq("serial_number" => [ "has already been taken" ])
    end

    it "AC-1.4 rejects missing title/author and a malformed serial number" do
      json_post "/api/v1/books", { book: { serial_number: "12345", title: " ", author: nil } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_response_schema_confirm(422)
      expect(response.media_type).to eq("application/problem+json")
      expect(json["errors"].keys).to contain_exactly("serial_number", "title", "author")
    end

    it "AC-1.4 rejects a body without the book key" do
      json_post "/api/v1/books", { title: "Dune" }.merge(unrelated: true)

      expect(response).to have_http_status(:unprocessable_content)
      assert_response_schema_confirm(422)
    end
  end

  describe "DELETE /api/v1/books/:serial_number (FR-2)" do
    it "AC-2.1/AC-2.2 soft-deletes an available book and keeps its history" do
      book = create(:book, serial_number: "000200")
      create(:loan, :returned, book:, borrowed_at: 20.days.ago)

      delete "/api/v1/books/000200"

      expect(response).to have_http_status(:no_content)
      assert_response_schema_confirm(204)
      expect(book.reload.deleted_at).to be_present
      expect(book.loans.count).to eq(1)

      get "/api/v1/books/000200"
      expect(response).to have_http_status(:not_found)

      get "/api/v1/books"
      expect(json["data"]).to be_empty
    end

    it "AC-2.3 refuses to delete a borrowed book (OQ-05)" do
      book = create(:book, serial_number: "000201")
      create(:loan, book:)

      delete "/api/v1/books/000201"

      expect(response).to have_http_status(:conflict)
      assert_response_schema_confirm(409)
      expect(book.reload.deleted_at).to be_nil
    end

    it "AC-2.4 returns 404 for an unknown serial number" do
      delete "/api/v1/books/999999"

      expect(response).to have_http_status(:not_found)
      assert_response_schema_confirm(404)
    end

    it "AC-2.4 returns 404 for an already deleted book" do
      create(:book, :deleted, serial_number: "000202")
      delete "/api/v1/books/000202"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v1/books (FR-3)" do
    let!(:available) { create(:book, serial_number: "000001", title: "Available") }
    let!(:borrowed) { create(:book, serial_number: "000002", title: "Borrowed") }
    let!(:loan) { create(:loan, book: borrowed) }

    before { create(:book, :deleted, serial_number: "000003") }

    it "AC-3.1/AC-3.2 lists books that are not deleted with their status" do
      get "/api/v1/books"

      expect(response).to have_http_status(:ok)
      assert_response_schema_confirm(200)
      expect(json["data"]).to eq([
        { "serial_number" => "000001", "title" => "Available", "author" => available.author,
          "status" => "available", "due_on" => nil },
        { "serial_number" => "000002", "title" => "Borrowed", "author" => borrowed.author,
          "status" => "borrowed", "due_on" => loan.due_on.iso8601 }
      ])
      expect(json["meta"]).to eq("page" => 1, "per_page" => 50, "total" => 2)
    end

    it "AC-3.3 uses a constant number of queries" do
      get "/api/v1/books" # warm up
      few = count_queries { get "/api/v1/books" }
      create_list(:book, 5).each { |b| create(:loan, book: b) }
      many = count_queries { get "/api/v1/books" }

      expect(many).to eq(few)
    end

    it "AC-3.4 filters by status" do
      get "/api/v1/books", params: { status: "borrowed" }

      assert_response_schema_confirm(200)
      expect(json["data"].pluck("serial_number")).to eq([ "000002" ])
      expect(json["meta"]["total"]).to eq(1)
    end

    it "AC-3.4 paginates" do
      get "/api/v1/books", params: { page: 2, per_page: 1 }

      assert_response_schema_confirm(200)
      expect(json["data"].pluck("serial_number")).to eq([ "000002" ])
      expect(json["meta"]).to eq("page" => 2, "per_page" => 1, "total" => 2)
    end

    [ { page: 0 }, { per_page: 201 }, { per_page: "abc" }, { status: "lost" } ].each do |params|
      it "AC-3.4 rejects invalid query #{params}" do
        get "/api/v1/books", params: params

        expect(response).to have_http_status(:unprocessable_content)
        assert_response_schema_confirm(422)
      end
    end
  end

  describe "GET /api/v1/books/:serial_number (FR-4)" do
    let(:reader) { create(:reader, card_number: "004211", full_name: "Ada Lovelace", email: "ada@example.com") }
    let(:book) { create(:book, serial_number: "000300") }

    it "AC-4.1/4.2/4.3 returns the book with its full loan history, newest first" do
      old = create(:loan, :returned, book:, reader:, borrowed_at: Time.utc(2026, 10, 1, 9), returned_at: Time.utc(2026, 10, 20, 9))
      current = create(:loan, book:, reader:, borrowed_at: Time.utc(2026, 12, 1, 9))

      get "/api/v1/books/000300"

      expect(response).to have_http_status(:ok)
      assert_response_schema_confirm(200)
      data = json["data"]
      expect(data).to include("serial_number" => "000300", "status" => "borrowed", "due_on" => current.due_on.iso8601)
      expect(data["current_loan"]["borrowed_at"]).to eq("2026-12-01T09:00:00.000Z")
      expect(data["loans"].pluck("borrowed_at")).to eq([ "2026-12-01T09:00:00.000Z", "2026-10-01T09:00:00.000Z" ])
      expect(data["loans"].last).to eq(
        "borrowed_at" => "2026-10-01T09:00:00.000Z",
        "due_on" => old.due_on.iso8601,
        "returned_at" => "2026-10-20T09:00:00.000Z",
        "reader" => { "card_number" => "004211", "full_name" => "Ada Lovelace", "email" => "ada@example.com" }
      )
    end

    it "AC-4.1 returns an empty history for a never-borrowed book" do
      get "/api/v1/books/#{book.serial_number}"

      assert_response_schema_confirm(200)
      expect(json["data"]).to include("status" => "available", "current_loan" => nil, "loans" => [])
    end

    it "AC-4.4 returns 404 for an unknown serial number" do
      get "/api/v1/books/123456"

      expect(response).to have_http_status(:not_found)
      assert_response_schema_confirm(404)
    end

    it "AC-4.4 returns 404 for a deleted book (OQ-24)" do
      create(:book, :deleted, serial_number: "000301")
      get "/api/v1/books/000301"

      expect(response).to have_http_status(:not_found)
    end
  end
end

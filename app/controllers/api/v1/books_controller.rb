module Api
  module V1
    class BooksController < ApplicationController
      include Paginated

      # FR-3
      def index
        books, meta = paginate(Book.kept.with_status(status_filter).preload(:active_loan).order(:serial_number))
        render json: { data: books.map { |book| BookSerializer.summary(book) }, meta: }
      end

      # FR-4
      def show
        book = Book.kept.includes(loans: :reader).find_by!(serial_number: params[:serial_number])
        render json: { data: BookSerializer.detail(book) }
      end

      # FR-1
      def create
        book = Book.create!(book_params)
        render json: { data: BookSerializer.summary(book, active_loan: nil) }, status: :created, location: api_v1_book_url(book)
      end

      # FR-2
      def destroy
        Books::Destroy.call(serial_number: params[:serial_number])
        head :no_content
      end

      private

      def book_params
        params.expect(book: [ :serial_number, :title, :author ])
      end

      def status_filter
        status = params[:status].presence
        return status if status.nil? || Book::STATUSES.include?(status)

        raise InvalidQueryParameter.new(:status, "must be one of: #{Book::STATUSES.join(', ')}")
      end
    end
  end
end

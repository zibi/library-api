module Api
  module V1
    # FR-5: PATCH /books/:serial_number/status with { status: borrowed | available, ... } (ADR-0006).
    class BookStatusesController < ApplicationController
      # The body is flat ({ "status": ... }), not wrapped under a resource key.
      wrap_parameters false

      FIELDS = {
        "borrowed" => %w[status card_number borrowed_on],
        "available" => %w[status returned_on]
      }.freeze

      def update
        # Unknown book → 404 before any input error (OQ-07e).
        Book.kept.find_by!(serial_number:)
        change_status
        render json: { data: BookSerializer.detail(Book.kept.includes(loans: :reader).find_by!(serial_number:)) }
      end

      private

      def serial_number
        params[:book_serial_number]
      end

      def change_status
        body = request.request_parameters
        status = body["status"]
        raise InvalidRequest.new({ status: [ "must be one of: #{FIELDS.keys.join(', ')}" ] }) unless FIELDS.key?(status)

        extra = body.keys - FIELDS[status]
        raise InvalidRequest.new(extra.index_with { [ "is not allowed when status is #{status}" ] }) if extra.any?

        if status == "borrowed"
          Loans::Borrow.call(serial_number:, card_number: body["card_number"], borrowed_on: body["borrowed_on"])
        else
          Loans::Return.call(serial_number:, returned_on: body["returned_on"])
        end
      end
    end
  end
end

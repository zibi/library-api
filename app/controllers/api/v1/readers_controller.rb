module Api
  module V1
    # FR-9 (OQ-01): create, list and show. Readers cannot be updated or deleted (DEF OQ-14, OQ-21).
    class ReadersController < ApplicationController
      include Paginated

      def index
        readers, meta = paginate(Reader.order(:card_number))
        render json: { data: readers.map { |reader| ReaderSerializer.call(reader) }, meta: }
      end

      def show
        render json: { data: ReaderSerializer.call(Reader.find_by!(card_number: params[:card_number])) }
      end

      def create
        reader = Reader.create!(reader_params)
        render json: { data: ReaderSerializer.call(reader) }, status: :created, location: api_v1_reader_url(reader)
      end

      private

      def reader_params
        params.expect(reader: [ :card_number, :full_name, :email, :time_zone ])
      end
    end
  end
end

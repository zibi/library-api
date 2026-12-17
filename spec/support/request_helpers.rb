module RequestHelpers
  def json
    response.parsed_body
  end

  def json_post(path, body)
    post path, params: body.to_json, headers: { "CONTENT_TYPE" => "application/json" }
  end

  def json_patch(path, body)
    patch path, params: body.to_json, headers: { "CONTENT_TYPE" => "application/json" }
  end

  # Counts application SQL statements (no schema/transaction noise) issued by the block.
  def count_queries(&block)
    count = 0
    counter = lambda do |*, payload|
      count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:sql].match?(/\A\s*(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/i)
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end
end

RSpec.configure do |config|
  config.include RequestHelpers, type: :request
end

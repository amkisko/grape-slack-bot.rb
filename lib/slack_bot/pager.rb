module SlackBot
  class Pager
    DEFAULT_PAGE = 1
    DEFAULT_LIMIT = 10

    attr_reader :source_cursor, :args, :limit, :page
    def initialize(source_cursor, args:, limit: nil, page: nil)
      @source_cursor = source_cursor
      @args = args
      @limit = positive_integer(limit || args&.[](:per_page) || DEFAULT_LIMIT)
      @page = positive_integer(page || args&.[](:page) || DEFAULT_PAGE)
    end

    def total_count
      @total_count ||= source_cursor.count
    end

    def pages_count
      (total_count + limit - 1) / limit
    end

    def offset
      (page - 1) * limit
    end

    def cursor
      source_cursor.limit(limit).offset(offset)
    end

    private

    def positive_integer(value)
      number = value.is_a?(String) ? Integer(value, 10, exception: false) : value
      return number if number.is_a?(Integer) && number.positive?

      raise Errors::InvalidPayloadError.new("Invalid pagination parameters")
    end
  end
end

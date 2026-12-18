require "active_support/core_ext/object"
require "active_support/core_ext/numeric/time"

module SlackBot
  class Callback
    CALLBACK_KEY_PREFIX = "slack-bot-callback".freeze
    CALLBACK_RECORD_EXPIRES_IN = 15.minutes.freeze

    def self.find(id, user: nil, config: nil)
      return if id.blank?

      callback = new(id: id, user: user, config: config)
      callback.reload
    rescue SlackBot::Errors::CallbackNotFound
      nil
    end

    def self.find_by_view_id(view_id, user: nil, config: nil)
      new(view_id: view_id, user: user, config: config).view_callback
    end

    def self.create(class_name:, user:, id: nil, channel_id: nil, config: nil, payload: nil, expires_in: nil, user_scope: nil)
      callback =
        new(id: id, class_name: class_name, user: user, channel_id: channel_id, payload: payload, config: config, expires_in: expires_in, user_scope: user_scope)
      callback.save!
      callback
    end

    def self.find_or_create(id:, class_name:, user:, channel_id: nil, config: nil, payload: nil, expires_in: nil, user_scope: nil)
      callback = find(id, user: user, config: config)
      return callback if callback.present?

      create(id: id, class_name: class_name, user: user, channel_id: channel_id, payload: payload, config: config, expires_in: expires_in, user_scope: user_scope)
    end

    attr_reader :data, :args, :config, :expires_in, :user_scope
    attr_accessor :id
    def initialize(id: nil, class_name: nil, user: nil, channel_id: nil, payload: nil, config: nil, expires_in: nil, user_scope: nil, view_id: nil)
      @id = id
      @user = user
      @data = {
        class_name: class_name,
        user_id: user&.id,
        channel_id: channel_id,
        view_id: view_id,
        payload: payload
      }
      @args = SlackBot::Args.new
      @config = config || SlackBot::Config.current_instance
      @expires_in = expires_in || CALLBACK_RECORD_EXPIRES_IN
      @user_scope = user_scope.nil? || user_scope
    end

    def reload
      cached_data = config.callback_storage!.read(storage_key)
      SlackBot::DevConsole.log_check("Read Slack callback")
      unless cached_data.is_a?(Hash) && cached_data[:user_id] == user_id && cached_data.key?(:args)
        raise SlackBot::Errors::CallbackNotFound
      end

      @data = cached_data
      args.raw_args = data.fetch(:args)
      self
    end

    def save
      @id = generate_id if id.blank?
      @data[:args] = args.to_s

      SlackBot::DevConsole.log_check("Write Slack callback")
      write_data(data)
    end

    def save!
      raise Errors::SlackApiError.new("Unable to store Slack callback") if save == false
    end

    def update(payload)
      return if id.blank?
      return if data.blank?

      @data[:payload] = if @data[:payload].is_a?(Hash)
        @data[:payload].merge(payload)
      else
        payload
      end

      save
    end

    def destroy
      return if id.blank?

      # The store cannot compare and delete atomically. Let the view index
      # expire so a concurrent replacement keeps its binding.
      config.callback_storage!.delete(storage_key)
    end

    def user
      return if user_id.blank?
      return if @user && @user.id != user_id

      @user || config.callback_user_finder!.call(user_id)
    end

    def user=(user)
      @user = user
      @data[:user_id] = user&.id
    end

    def class_name
      data[:class_name]
    end

    def class_name=(class_name)
      @data[:class_name] = class_name
    end

    def channel_id
      data[:channel_id]
    end

    def channel_id=(channel_id)
      @data[:channel_id] = channel_id
    end

    def payload
      data[:payload]
    end

    def payload=(payload)
      @data[:payload] = payload
    end

    def view_id
      data[:view_id]
    end

    def view_id=(view_id)
      @data[:view_id] = view_id
    end

    def handler_class=(handler_class)
      new_class_name = handler_class&.name
      config.find_handler_class(new_class_name)

      self.class_name = new_class_name
    end

    def handler_class
      return if class_name.blank?

      config.find_handler_class(class_name)
    end

    def method_missing(method_name, *args, &block)
      return data[method_name.to_sym] if data.key?(method_name.to_sym)
      return data[:payload][method_name.to_s] if data[:payload].is_a?(Hash) && data[:payload].key?(method_name.to_s)

      super
    end

    def respond_to_missing?(method_name, include_private = false)
      data.key?(method_name.to_sym) || (data[:payload].is_a?(Hash) && data[:payload].key?(method_name.to_s)) || super
    end

    def read_view_callback_id
      view_callback&.id
    end

    def view_callback
      return if view_id.blank?

      callback_id = config.callback_storage!.read(storage_key(:view))
      return unless callback_id.is_a?(String) && callback_id.present?

      record = self.class.find(callback_id, user: @user, config: config)
      record if record&.view_id == view_id
    end

    private

    def generate_id
      SecureRandom.hex(10)
    end

    def storage_key(kind = :callback)
      if @user&.id.blank?
        raise SlackBot::Errors::SlackApiError.new("User is required for scoped callback")
      end
      raise SlackBot::Errors::CallbackNotFound if @user.id != user_id

      scope = Rack::Utils.escape(@user.id.to_s)
      return "#{CALLBACK_KEY_PREFIX}:v#{scope}:#{view_id}" if kind == :view

      "#{CALLBACK_KEY_PREFIX}:u#{scope}:#{id}"
    end

    def write_data(data)
      storage = config.callback_storage!
      saved = storage.write(storage_key, data, expires_in: expires_in)
      return saved if saved == false || view_id.blank?

      storage.write(storage_key(:view), id, expires_in: expires_in)
    end
  end
end

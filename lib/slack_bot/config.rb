require "active_support"
require "active_support/core_ext/object"

module SlackBot
  class Config
    def self.current_instance
      @@current_instances ||= {}
      @@current_instances[name] ||= new
    end

    def self.configure(&)
      current_instance.instance_eval(&)
    end

    attr_reader :callback_storage_instance
    def callback_storage(klass)
      @callback_storage_instance = klass
    end

    def callback_storage!
      return @callback_storage_instance if @callback_storage_instance

      raise SlackBot::Errors::ConfigurationError.new(
        "callback_storage is not configured; call SlackBot::Config.configure { |config| config.callback_storage ... }"
      )
    end

    attr_reader :callback_user_finder_method
    def callback_user_finder(method_lambda)
      @callback_user_finder_method = method_lambda
    end

    def callback_user_finder!
      return @callback_user_finder_method if @callback_user_finder_method

      raise SlackBot::Errors::ConfigurationError.new(
        "callback_user_finder is not configured; call SlackBot::Config.configure { |config| config.callback_user_finder ... }"
      )
    end

    attr_reader :user_session_resolver_method
    def user_session_resolver(method_lambda)
      @user_session_resolver_method = method_lambda
    end

    def user_session_resolver!
      return @user_session_resolver_method if @user_session_resolver_method

      raise SlackBot::Errors::ConfigurationError.new(
        "user_session_resolver is not configured; call SlackBot::Config.configure { |config| config.user_session_resolver ... }"
      )
    end

    attr_reader :event_dispatcher_method
    def event_dispatcher(method_lambda)
      @event_dispatcher_method = method_lambda
    end

    def use(schema)
      Schema::Registrar.new(self).register(schema)
    end
    alias_method :mount, :use

    def interaction(interaction_klass, handler_name: nil)
      handler_name ||= interaction_klass.name
      handler_class(handler_name, interaction_klass)
    end

    def event_handlers
      @event_handlers ||= {}
    end

    def event(event_type, event_klass, handler_name: nil)
      handler_name ||= event_klass.name
      handler_class(handler_name, event_klass)
      event_handlers[event_type.to_sym] = event_klass
    end

    def find_event_handler(event_type)
      event_handlers[event_type.to_sym]
    end

    def slash_command_endpoint(url_token, command_klass = nil, handler_name: nil, &)
      @slash_command_endpoints ||= {}
      @slash_command_endpoints[url_token.to_sym] ||=
        begin
          endpoint =
            SlashCommandEndpointConfig.new(
              url_token,
              command_klass: command_klass,
              config: self,
              handler_name: handler_name
            )
          endpoint.instance_eval(&) if block_given?
          endpoint
        end
    end

    def slash_command_endpoints
      @slash_command_endpoints ||= {}
    end

    def find_slash_command_config(url_token, command, text)
      endpoint_config = slash_command_endpoints[url_token.to_sym]
      return if endpoint_config.blank?

      endpoint_config.find_command_config(text.to_s) || endpoint_config
    end

    def menu_options(action_id, klass)
      @menu_options ||= {}
      @menu_options[action_id.to_sym] = klass
    end

    def find_menu_options(action_id)
      @menu_options&.[](action_id&.to_sym)
    end

    alias_method :block_suggestion, :menu_options

    def shortcut(callback_id, klass)
      register_interaction_callback("shortcut", callback_id, klass)
    end

    def message_action(callback_id, klass)
      register_interaction_callback("message_action", callback_id, klass)
    end

    def view_closed(callback_id, klass)
      register_interaction_callback("view_closed", callback_id, klass)
    end

    def find_interaction_callback(type, callback_id)
      @interaction_callbacks&.dig(type, callback_id.to_s)
    end

    def block_action(action_id, interaction_klass, handler_name: nil)
      @block_actions ||= {}
      @block_actions[action_id.to_sym] = interaction_klass
      interaction(interaction_klass, handler_name: handler_name)
    end

    def find_block_action(action_id)
      @block_actions ||= {}
      @block_actions[action_id.to_sym]
    end

    def handler_class(class_name, klass)
      @handler_classes ||= {}
      return if class_name.nil?

      @handler_classes[class_name.to_sym] = klass
    end

    def find_handler_class(class_name)
      @handler_classes ||= {}
      return if class_name.nil?

      @handler_classes.fetch(class_name.to_sym)
    rescue KeyError
      raise SlackBot::Errors::HandlerClassNotFound.new(class_name, handler_classes: @handler_classes)
    end

    private

    def register_interaction_callback(type, callback_id, klass)
      @interaction_callbacks ||= {}
      (@interaction_callbacks[type] ||= {})[callback_id.to_s] = klass
      interaction(klass)
    end
  end

  class SlashCommandEndpointConfig
    attr_reader :url_token, :command_klass, :routes, :config
    def initialize(url_token, config:, command_klass: nil, routes: {}, handler_name: nil)
      @url_token = url_token
      @command_klass = command_klass
      @routes = routes
      @config = config

      if command_klass.present?
        handler_name ||= command_klass.name
        config.handler_class(handler_name, command_klass)
      end
    end

    def command(command_token, command_klass, handler_name: nil, &)
      @command_configs ||= {}
      @command_configs[command_token.to_sym] ||=
        begin
          command =
            SlashCommandConfig.new(
              command_klass: command_klass,
              token: command_token,
              endpoint: self,
              handler_name: handler_name
            )
          command.instance_eval(&) if block_given?
          command
        end
    end

    def command_configs
      @command_configs ||= {}
    end

    def find_command_config(text)
      match = nil
      routes.each_key do |key|
        next unless text.start_with?(key)
        next unless text == key || /\s/.match?(text[key.length])

        match = key if !match || key.length > match.length
      end
      routes[match] if match
    end

    def full_token
      ""
    end
  end

  class SlashCommandConfig
    def self.delimiter
      " "
    end

    attr_accessor :command_klass, :token, :parent_configs, :endpoint
    def initialize(command_klass:, token:, endpoint:, parent_configs: [], handler_name: nil)
      @command_klass = command_klass
      @token = token
      @parent_configs = parent_configs || []
      @endpoint = endpoint

      endpoint.routes[full_token] = self

      handler_name ||= command_klass.name
      endpoint.config.handler_class(handler_name, command_klass)
    end

    def argument_command(argument_token, klass = nil, &)
      @argument_command_configs ||= {}
      @argument_command_configs[argument_token.to_sym] ||=
        SlashCommandConfig.new(
          command_klass: klass || command_klass,
          token: argument_token,
          parent_configs: parent_configs + [self],
          endpoint: endpoint
        )

      command_config = @argument_command_configs[argument_token.to_sym]
      command_config.instance_eval(&) if block_given?

      command_config
    end

    def find_argument_command_config(argument_token)
      @argument_command_configs ||= {}
      @argument_command_configs[argument_token.to_sym]
    end

    def full_token
      [parent_configs.map(&:token), token].flatten.compact.join(
        self.class.delimiter
      )
    end

    def url_token
      endpoint.url_token
    end
  end
end

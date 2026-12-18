# frozen_string_literal: true

RSpec.configure do |config|
  config.after do
    SlackBot::DevConsole.enabled = false
    if SlackBot::DevConsole.instance_variable_defined?(:@logger)
      SlackBot::DevConsole.remove_instance_variable(:@logger)
    end
  end
end

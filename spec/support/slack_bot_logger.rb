# frozen_string_literal: true

RSpec.configure do |config|
  config.before do
    allow(SlackBot::Logger).to receive(:info)
    allow(SlackBot::Logger).to receive(:error)
    allow(SlackBot::Logger).to receive(:warn)
    allow(SlackBot::Logger).to receive(:debug)
  end
end

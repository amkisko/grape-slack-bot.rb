# frozen_string_literal: true

require "spec_helper"

RSpec.describe SlackBot::DevConsole, order: :defined do
  it "enables logging for one example" do
    described_class.enabled = true
    described_class.logger = SlackBot::Logger.new

    expect(described_class).to be_enabled
  end

  it "does not leave DevConsole enabled for later examples" do
    expect(described_class).not_to be_enabled
  end

  it "does not print slash-command lines when disabled" do
    expect {
      described_class.log_input("Slack slash command")
    }.not_to output.to_stdout
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StyleguideConstraint do
  def with_env(name)
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(name))
  end

  %w[development test].each do |env|
    it "exposes the styleguide in #{env}" do
      with_env(env)

      expect(described_class.matches?(nil)).to be(true)
    end
  end

  it 'hides the styleguide in production' do
    with_env('production')

    expect(described_class.matches?(nil)).to be(false)
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationCable::Connection, type: :channel do
  it 'identifies the user signed in by the session cookie' do
    user = create(:user)
    connect '/cable', env: { 'warden' => instance_double(Warden::Proxy, user: user) }

    expect(connection.current_user).to eq(user)
  end

  it 'rejects a visitor who is not signed in' do
    expect { connect '/cable', env: { 'warden' => instance_double(Warden::Proxy, user: nil) } }
      .to have_rejected_connection
  end
end

# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db/migrate/20261219120000_rename_gift_idea_statuses')

# DDL / données brutes : on désactive les fixtures transactionnelles et on remet le schéma à jour après.
RSpec.describe RenameGiftIdeaStatuses do
  self.use_transactional_tests = false

  let(:connection) { ActiveRecord::Base.connection }
  # Version juste avant cette migration : on ne redescend que les migrations de ce changement.
  let(:previous_version) do
    migration_context.migrations.map(&:version).select { |version| version < 20_261_219_120_000 }.max
  end
  let(:migration_context) { ActiveRecord::Base.connection_pool.migration_context }

  def insert_idea(user_id, status, buyer_id = nil)
    connection.select_value(<<~SQL.squish)
      INSERT INTO gift_ideas (title, status, created_by_id, buyer_id, created_at, updated_at)
      VALUES ('#{status}', #{status.nil? ? 'NULL' : connection.quote(status)}, #{user_id}, #{buyer_id || 'NULL'}, NOW(), NOW())
      RETURNING id
    SQL
  end

  def status_of(id)
    connection.select_value("SELECT status FROM gift_ideas WHERE id = #{id}")
  end

  def buyer_of(id)
    connection.select_value("SELECT buyer_id FROM gift_ideas WHERE id = #{id}")
  end

  let!(:user_id) do
    connection.select_value(<<~SQL.squish)
      INSERT INTO users (email, encrypted_password, name, created_at, updated_at)
      VALUES ('mig-#{SecureRandom.hex(4)}@example.com', 'x', 'Mig', NOW(), NOW())
      RETURNING id
    SQL
  end

  before { migration_context.down(previous_version) if migration_context.current_version > previous_version }

  after do
    migration_context.migrate
    connection.execute('DELETE FROM gift_recipients')
    connection.execute('DELETE FROM gift_ideas')
    connection.execute("DELETE FROM users WHERE id = #{user_id}")
    GiftIdea.reset_column_information
  end

  it 'maps legacy statuses' do
    ids = [insert_idea(user_id, 'proposed'), insert_idea(user_id, 'buying', user_id),
           insert_idea(user_id, 'bought', user_id), insert_idea(user_id, nil)]

    migration_context.migrate

    expect(ids.map { |id| status_of(id) }).to eq(%w[available reserved bought available])
    expect(ids.map { |id| buyer_of(id) }).to eq([nil, user_id, user_id, nil])
    expect(connection.select_value('SELECT COUNT(*) FROM gift_ideas')).to eq(4)
  end

  it 'rolls back' do
    migration_context.migrate
    ids = [insert_idea(user_id, 'available'), insert_idea(user_id, 'reserved', user_id),
           insert_idea(user_id, 'bought', user_id), insert_idea(user_id, 'shared', user_id),
           insert_idea(user_id, 'shared')]

    migration_context.down(previous_version)

    expect(ids.map { |id| status_of(id) }).to eq(%w[proposed buying bought buying proposed])
  end
end

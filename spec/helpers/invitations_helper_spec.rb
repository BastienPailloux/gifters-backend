# frozen_string_literal: true

require 'rails_helper'

RSpec.describe InvitationsHelper, type: :helper do
  def members(*names)
    names.map { |name| build(:user, name: name) }
  end

  around { |example| I18n.with_locale(:fr) { example.run } }

  it 'names up to three members, then counts the others' do
    expect(helper.members_sentence(members('Claire', 'Marc', 'Mamie', 'Léa', 'Paul')))
      .to eq('Claire, Marc, Mamie et 2 autres sont déjà dans le cercle.')
    expect(helper.members_sentence(members('Claire', 'Marc', 'Mamie', 'Léa')))
      .to eq('Claire, Marc, Mamie et 1 autre sont déjà dans le cercle.')
  end

  it 'agrees with a single member' do
    expect(helper.members_sentence(members('Claire'))).to eq('Claire est déjà dans le cercle.')
    expect(helper.members_sentence(members('Claire', 'Marc'))).to eq('Claire et Marc sont déjà dans le cercle.')
  end
end

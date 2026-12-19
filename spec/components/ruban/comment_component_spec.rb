# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::CommentComponent, type: :component, locale: :fr do
  let(:claire) { build_stubbed(:user, name: 'Claire') }
  let(:idea) { build_stubbed(:gift_idea) }
  let(:comment) do
    build_stubbed(:comment, gift_idea: idea, user: claire, body: "Je la commande vendredi.\nLivraison chez moi.",
                            created_at: 2.hours.ago)
  end

  before { render_inline(described_class.new(comment: comment)) }

  it 'shows the avatar, the author, how long ago and the message' do
    expect(page).to have_css("li#comment_#{comment.id}")
    expect(page).to have_css('[aria-hidden="true"]', text: 'C') # the name follows
    expect(page).to have_css('strong', text: 'Claire')
    expect(page).to have_text("il y a 2\u00A0h")
    expect(page).to have_css('p', text: 'Je la commande vendredi.')
    expect(page).to have_css('p br')
  end

  it 'renders a delete button, hidden until the page knows the viewer is the author' do
    button = page.find('button', text: 'Supprimer', visible: :all)
    expect(button[:hidden]).not_to be_nil
    expect(button.ancestor('form')[:action]).to eq("/cadeaux/#{idea.id}/discussion/#{comment.id}")
    expect(page).to have_css("[data-discussion-target='delete'][data-author-id='#{claire.id}']", visible: :all)
  end
end

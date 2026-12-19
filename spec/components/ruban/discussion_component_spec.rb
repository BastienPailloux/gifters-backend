# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::DiscussionComponent, type: :component, locale: :fr do
  let(:circle) { create(:group) }
  let(:alice) { create(:user, name: 'Alice') }
  let(:bob) { create(:user, name: 'Bob') }
  let(:paul) { create(:user, name: 'Paul') }
  let(:idea) do
    idea = build(:gift_idea, created_by: alice, recipients: [paul])
    idea.save!(validate: false)
    idea
  end

  before { [alice, bob, paul].each { |user| create(:membership, user: user, group: circle) } }

  def render_discussion(viewer: bob)
    render_inline(described_class.new(gift_idea: idea, viewer: viewer))
  end

  it 'shows the title with the number of messages, and the messages from oldest to newest' do
    idea.comments.create!(user: alice, body: 'Premier', created_at: 1.hour.ago)
    idea.comments.create!(user: bob, body: 'Second')
    render_discussion

    expect(page).to have_css('h2', text: 'Discussion · 2')
    expect(page.all("##{described_class.list_id(idea)} > li[id^='comment_']").map(&:text).join)
      .to match(/Premier.*Second/m)
  end

  it 'has an empty state and no counter without messages' do
    render_discussion

    expect(page).to have_css('h2', exact_text: 'Discussion')
    expect(page).to have_css("##{described_class.list_id(idea)} li", text: 'Pas encore de message', visible: :all)
  end

  it 'subscribes to the live updates through the authorized channel' do
    render_discussion

    source = page.find('turbo-cable-stream-source', visible: :all)
    expect(source[:channel]).to eq('DiscussionChannel')
    expect(source['data-gift-idea-id']).to eq(idea.id.to_s)
    expect(source['signed-stream-name']).to be_nil # nothing Turbo::StreamsChannel would accept
  end

  it 'tells the page who the viewer is, to show their own delete buttons' do
    render_discussion

    expect(page).to have_css("[data-controller='discussion'][data-discussion-viewer-id-value='#{bob.id}']")
  end

  it 'has a labelled message field and a send button' do
    render_discussion

    expect(page).to have_css("form[action='/cadeaux/#{idea.id}/discussion']")
    expect(page).to have_field('Message', placeholder: 'Écrire au groupe…')
    expect(page).to have_button('Envoyer')
  end

  it 'renders nothing for the recipient' do
    render_discussion(viewer: paul)

    expect(page).to have_no_css('section')
  end
end

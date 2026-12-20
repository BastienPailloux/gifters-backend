# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::ActivityComponent, type: :component, locale: :fr do
  let(:claire) { build_stubbed(:user, name: 'Claire') }
  let(:christmas) { build_stubbed(:occasion, title: 'Noël') }
  let(:circle) { build_stubbed(:group, name: 'Les copains de Toulouse') }

  def entry(verb, subjects:, occasion: nil, group: nil, at: 2.hours.ago)
    Activity::Feed::Entry.new(verb: verb, actor: claire, subjects: subjects, occasion: occasion, group: group, at: at)
  end

  def wishes(count)
    Array.new(count) { build_stubbed(:gift_idea, occasion: christmas) }
  end

  it 'shows the avatar, the person and how long ago' do
    render_inline(described_class.new(entry: entry('wish_added', subjects: wishes(1))))

    expect(page).to have_css('li [aria-hidden="true"]', text: 'C')
    expect(page).to have_css('strong', text: 'Claire')
    expect(page).to have_text("il y a 2\u00A0h")
  end

  it 'counts the wishes added for an occasion' do
    render_inline(described_class.new(entry: entry('wish_added', subjects: wishes(3), occasion: christmas)))

    expect(page).to have_text('Claire a ajouté 3 souhaits pour Noël')
  end

  it 'reads well for a single wish without occasion' do
    render_inline(described_class.new(entry: entry('wish_added', subjects: wishes(1))))

    expect(page).to have_text('Claire a ajouté un souhait')
    expect(page).to have_no_text('pour')
  end

  it 'names the group gift someone takes part in' do
    gift = build_stubbed(:gift_idea, title: 'Maison de poupée')
    render_inline(described_class.new(entry: entry('group_gift_joined', subjects: [gift])))

    expect(page).to have_text("Claire participe à «\u00A0Maison de poupée\u00A0»")
  end

  it 'names the circle someone joined' do
    render_inline(described_class.new(entry: entry('member_joined', subjects: [build_stubbed(:membership)],
                                                                    group: circle)))

    expect(page).to have_text('Claire a rejoint Les copains de Toulouse')
  end

  it 'escapes names' do
    claire.name = '<b>Claire</b>'
    render_inline(described_class.new(entry: entry('wish_added', subjects: wishes(1))))

    expect(page).to have_no_css('b')
    expect(page).to have_text('<b>Claire</b>')
  end
end

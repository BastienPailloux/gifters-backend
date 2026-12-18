# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::ThumbnailComponent, type: :component do
  it 'shows a Ruban icon on Kraft without image' do
    render_inline(described_class.new)

    expect(page).to have_css('div.bg-kraft.text-ruban.size-20 svg[aria-hidden="true"]')
  end

  it 'shows a decorative image when given one' do
    render_inline(described_class.new(image_url: 'https://example.com/a.jpg'))

    expect(page).to have_css('img[src="https://example.com/a.jpg"][alt=""]')
    expect(page).to have_no_css('svg')
  end

  it 'accepts another icon and a smaller size' do
    render_inline(described_class.new(icon: :link, size: :sm))

    expect(page).to have_css('div.size-14 svg')
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FlashComponent, type: :component do
  it 'renders nothing when the flash is empty' do
    render_inline(described_class.new(flash: {}))

    expect(page).to have_no_css("[role='status']")
    expect(page).to have_no_css("[role='alert']")
  end

  it 'renders a notice as a status message' do
    render_inline(described_class.new(flash: { 'notice' => 'Saved' }))

    expect(page).to have_css("[role='status']", text: 'Saved')
  end

  it 'renders an alert as an alert message' do
    render_inline(described_class.new(flash: { 'alert' => 'Oops' }))

    expect(page).to have_css("[role='alert']", text: 'Oops')
  end

  it 'renders inside the page container by default' do
    render_inline(described_class.new(flash: { 'notice' => 'Saved' }))

    expect(page).to have_css('div.max-w-5xl.px-5 [role="status"]')
  end

  it 'fits the surrounding column when embedded (auth screens)' do
    render_inline(described_class.new(flash: { 'notice' => 'Saved' }, embedded: true))

    expect(page).to have_css('[role="status"]', text: 'Saved')
    expect(page).to have_no_css('.max-w-5xl')
  end
end

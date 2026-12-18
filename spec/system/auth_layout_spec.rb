# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Auth layout ribbon', type: :system do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  # Center of the knot, and the point where the two ribbon bands cross.
  let(:geometry_script) do
    <<~JS
      (() => {
        const rect = (sel) => document.querySelector(sel).getBoundingClientRect();
        const h = rect('[data-ribbon="horizontal"]');
        const v = rect('[data-ribbon="vertical"]');
        const k = rect('[data-ribbon="knot"]');
        const crossing = { x: v.left + v.width / 2, y: h.top + h.height / 2 };
        const top = document.elementFromPoint(crossing.x, crossing.y);
        return {
          crossing,
          knot: { x: k.left + k.width / 2, y: k.top + k.height / 2 },
          bowOnTop: !!top.closest('[data-ribbon="bow"]'),
          decorative: document.querySelector('[data-ribbon="bow"]').getAttribute('aria-hidden')
        };
      })()
    JS
  end

  [[1400, 1000], [390, 844]].each do |width, height|
    it "ties a bow where the ribbon bands cross (#{width}x#{height})" do
      page.current_window.resize_to(width, height)
      visit new_user_session_path

      geometry = page.evaluate_script(geometry_script)

      expect(geometry['knot']['x']).to be_within(2).of(geometry['crossing']['x'])
      expect(geometry['knot']['y']).to be_within(2).of(geometry['crossing']['y'])
      expect(geometry['bowOnTop']).to be true
      expect(geometry['decorative']).to eq('true')
    end
  end
end

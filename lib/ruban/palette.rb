# frozen_string_literal: true

module Ruban
  # Colors of the "Ruban" charte, mirrored by the Tailwind @theme tokens in
  # app/assets/tailwind/application.css (a spec keeps both in sync), and the
  # WCAG contrast rules the components follow.
  module Palette
    COLORS = {
      ruban: '#D23A22',        # actions: one red button per screen
      ruban_fonce: '#A82B17',  # hover, Ruban text on Kraft
      ruban_encre: '#8F2614',  # text on ruban-pale
      ruban_pale: '#FBE3DE',   # "Réservé par toi"
      beurre: '#FFD45C',       # celebration: countdowns, shared gifts
      beurre_pale: '#FFE28F',  # second stripe of the secret band
      encre: '#1B1722',        # text
      encre_douce: '#4A4452',  # secondary text
      encre_pale: '#6B6573',   # muted text (never on Beurre)
      sapin: '#1E5A47',        # bought, success
      sapin_pale: '#DCEBE5',   # "Acheté"
      papier: '#FFFCF7',       # page background
      kraft: '#F3EDE4',        # surfaces
      trait: '#E6DFD5',        # borders
      blanc: '#FFFFFF'         # cards, secondary buttons
    }.freeze

    # [text, background] pairs used by the components: all at 4.5:1 or more.
    TEXT_PAIRS = [
      %i[encre papier], %i[encre kraft], %i[encre blanc], %i[encre beurre], %i[encre beurre_pale],
      %i[encre_douce papier], %i[encre_douce kraft], %i[encre_douce blanc],
      %i[encre_pale papier], %i[encre_pale kraft], %i[encre_pale blanc],
      %i[blanc ruban], %i[ruban papier], %i[ruban blanc], %i[ruban_fonce kraft],
      %i[blanc ruban_fonce], %i[ruban_fonce papier], %i[ruban_fonce blanc], # hover states
      %i[ruban_encre ruban_pale],
      %i[blanc sapin], %i[sapin blanc], %i[sapin papier], %i[sapin sapin_pale], %i[sapin_pale sapin],
      %i[beurre encre], %i[papier encre]
    ].freeze

    # Pairs that look fine but fail WCAG AA: do not use them for text.
    FORBIDDEN_PAIRS = [
      %i[ruban kraft], # use ruban_fonce on Kraft
      %i[encre_pale beurre], # only encre on Beurre
      %i[ruban_pale ruban] # white on Ruban (error flash)
    ].freeze

    module_function

    # WCAG 2.x contrast ratio between two "#RRGGBB" colors.
    def contrast(foreground, background)
      lighter, darker = [luminance(foreground), luminance(background)].sort.reverse
      (lighter + 0.05) / (darker + 0.05)
    end

    def luminance(hex)
      red, green, blue = hex.delete('#').scan(/../).map { |channel| linearize(channel.to_i(16) / 255.0) }
      (0.2126 * red) + (0.7152 * green) + (0.0722 * blue)
    end

    def linearize(channel)
      channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
    end
  end
end

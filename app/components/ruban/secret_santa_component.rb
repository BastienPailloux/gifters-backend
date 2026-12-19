# frozen_string_literal: true

module Ruban
  # Tirage au sort d'une occasion (GIF-12) : « Tu offres à Marc · budget 40 € — Voir », ou pour
  # l'admin qui n'y prend pas part, seulement « Tirage au sort fait ». Chaque cible est celle du
  # spectateur (giver: nil) ou d'un de ses enfants gérés (giver: "Léa"). « Voir » mène à la liste
  # de souhaits de la cible quand l'écran la fournit (`wishlist_url`).
  #
  #   render Ruban::SecretSantaComponent.for(occasion, viewer: current_user,
  #                                          wishlist_url: ->(user) { liste_path(user) })
  class SecretSantaComponent < ApplicationComponent
    # Rien n'est lu ni rendu sans tirage activé, ni pour qui ne voit pas l'occasion.
    def self.for(occasion, viewer:, wishlist_url: nil)
      unless occasion.secret_santa? && OccasionPolicy.new(viewer, occasion).show_secret_santa?
        return new(drawn: false, budget: nil, targets: [], visible: false)
      end

      new(drawn: occasion.drawn?, budget: occasion.budget, targets: targets_for(occasion, viewer, wishlist_url))
    end

    # La cible du spectateur d'abord (giver: nil), puis celles de ses enfants gérés.
    def self.targets_for(occasion, viewer, wishlist_url)
      targets = occasion.secret_santa_assignments_for(viewer).map do |row|
        { giver: (row.giver.name unless row.giver_id == viewer.id), receiver: row.receiver.name,
          url: wishlist_url&.call(row.receiver) }
      end
      targets.sort_by { |target| target[:giver].to_s }
    end
    private_class_method :targets_for

    def initialize(drawn:, budget:, targets:, visible: true)
      super()
      @drawn = drawn
      @budget = budget
      @targets = targets
      @visible = visible
    end

    def render?
      @visible
    end

    def call
      tag.section(class: 'flex flex-col gap-3 rounded-[20px] border border-trait bg-white p-4') do
        safe_join([header, *body])
      end
    end

    private

    def header
      tag.div(class: 'flex items-center justify-between gap-3') do
        safe_join([tag.strong(t('ruban.secret_santa.title'), class: 'text-[15px]'),
                   status_pill])
      end
    end

    def status_pill
      if @drawn
        render(PillComponent.new(tone: :sapin, size: :sm).with_content(t('ruban.secret_santa.drawn')))
      else
        render(PillComponent.new(size: :sm).with_content(t('ruban.secret_santa.pending')))
      end
    end

    def body
      return [tag.p(t('ruban.secret_santa.not_drawn'), class: 'text-sm text-encre-douce')] unless @drawn
      return [tag.p(t('ruban.secret_santa.done'), class: 'text-sm text-encre-douce')] if @targets.empty?

      @targets.map { |target| target_row(target) } +
        [tag.p(t('ruban.secret_santa.secret'), class: 'text-[13px] text-encre-douce')]
    end

    def target_row(target)
      tag.div(class: 'flex items-center justify-between gap-3') do
        safe_join([tag.p(target_line(target), class: 'text-[15px] font-semibold'), see_link(target[:url])].compact)
      end
    end

    def target_line(target)
      line = if target[:giver]
               t('ruban.secret_santa.child_offers_to', giver: target[:giver], name: target[:receiver])
             else
               t('ruban.secret_santa.you_offer_to', name: target[:receiver])
             end
      return line if @budget.blank?

      [line, t('ruban.secret_santa.budget', amount: t('ruban.amount', amount: amount(@budget)))].join(' · ')
    end

    def see_link(url)
      return if url.blank?

      link_to(t('ruban.secret_santa.see'), url, class: 'text-[15px] font-semibold text-ruban hover:text-ruban-fonce')
    end
  end
end

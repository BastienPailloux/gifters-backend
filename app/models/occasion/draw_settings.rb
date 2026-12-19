# frozen_string_literal: true

class Occasion
  # Réglages du tirage au sort par l'admin du cercle (GIF-12) : activation, budget commun,
  # participants et exclusions. Changer les participants ou les exclusions, ou désactiver le
  # tirage, annule le tirage déjà fait (Occasion::Draw#cancel_draw!) : il faut le refaire.
  module DrawSettings
    # Un argument nil (ou absent) ne change rien. participant_ids: [] revient à tout le cercle ;
    # exclusions: [[user_id, user_id], …], dans n'importe quel ordre.
    def configure_secret_santa!(enabled: nil, budget: :unchanged, participant_ids: nil, exclusions: nil)
      transaction do
        assign_draw_settings(enabled, budget)
        new_participants = changed_participants(participant_ids)
        new_exclusions = changed_exclusions(exclusions)
        replace_participants!(new_participants) if new_participants
        replace_exclusions!(new_exclusions) if new_exclusions
        save!
        cancel_draw! if drawn? && (!secret_santa? || new_participants || new_exclusions)
      end
    end

    private

    def assign_draw_settings(enabled, budget)
      self.secret_santa = enabled unless enabled.nil?
      self.budget = budget unless budget == :unchanged
    end

    # Sélection voulue, rangée ; nil si elle ne change pas.
    def changed_participants(ids)
      return if ids.nil?

      wanted = ids.map(&:to_i).uniq.sort
      wanted unless wanted == occasion_participants.pluck(:user_id).sort
    end

    # Paires voulues, rangées ; nil si elles ne changent pas.
    def changed_exclusions(pairs)
      return if pairs.nil?

      wanted = pairs.map { |a, b| [a.to_i, b.to_i].sort }.uniq.sort
      wanted unless wanted == secret_santa_exclusions.map(&:pair).sort
    end

    def replace_participants!(ids)
      occasion_participants.delete_all
      ids.each { |user_id| occasion_participants.create!(user_id: user_id) }
      occasion_participants.reset
    end

    def replace_exclusions!(pairs)
      secret_santa_exclusions.delete_all
      pairs.each { |a, b| secret_santa_exclusions.create!(user_id: a, excluded_user_id: b) }
      secret_santa_exclusions.reset
    end
  end
end

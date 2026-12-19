# frozen_string_literal: true

class Occasion
  # Réglages du tirage au sort par l'admin du cercle (GIF-12) : activation, budget commun,
  # participants et exclusions. Changer les participants ou les exclusions, ou désactiver le
  # tirage, annule le tirage déjà fait (Occasion::Draw#cancel_draw!) : il faut le refaire, ce qui
  # n'est plus possible une fois l'occasion passée, d'où le refus dans ce cas.
  #
  # Une seule exclusion par personne (le couple ; parent / enfant géré est automatique) : avec
  # assez d'exclusions, l'admin pourrait ne laisser qu'un tirage possible et connaître les paires.
  module DrawSettings
    MAX_EXCLUSIONS_PER_PERSON = 1

    # Un argument nil (ou absent) ne change rien. participant_ids: [] revient à tout le cercle ;
    # exclusions: [[user_id, user_id], …], dans n'importe quel ordre.
    def configure_secret_santa!(enabled: nil, budget: :unchanged, participant_ids: nil, exclusions: nil)
      with_lock do
        assign_draw_settings(enabled, budget)
        new_participants = changed_participants(participant_ids)
        new_exclusions = changed_exclusions(exclusions)
        cancel = cancels_draw?(new_participants, new_exclusions)
        raise Draw::Error, :past if cancel && past?

        replace_participants!(new_participants) if new_participants
        replace_exclusions!(new_exclusions) if new_exclusions
        save!
        cancel_draw! if cancel
      end
    end

    private

    def cancels_draw?(new_participants, new_exclusions)
      # [] est un changement (retour à tout le cercle, exclusions retirées) : seul nil n'en est pas un.
      drawn? && (!secret_santa? || !new_participants.nil? || !new_exclusions.nil?)
    end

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
      check_exclusions_per_person!(pairs)
      secret_santa_exclusions.delete_all
      pairs.each { |a, b| secret_santa_exclusions.create!(user_id: a, excluded_user_id: b) }
      secret_santa_exclusions.reset
    end

    def check_exclusions_per_person!(pairs)
      return if pairs.flatten.tally.values.all? { |count| count <= MAX_EXCLUSIONS_PER_PERSON }

      errors.add(:secret_santa_exclusions, :too_many_per_person, count: MAX_EXCLUSIONS_PER_PERSON)
      raise ActiveRecord::RecordInvalid, self
    end
  end
end

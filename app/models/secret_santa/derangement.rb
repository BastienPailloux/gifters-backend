# frozen_string_literal: true

module SecretSanta
  # Tirage au sort (GIF-12) : chaque participant reçoit une cible, chacun est la cible d'une seule
  # personne, personne ne se tire soi-même, et aucune paire exclue (dans un sens ou dans l'autre)
  # n'est tirée. Calcul pur sur des identifiants, sans base de données.
  #
  #   SecretSanta::Derangement.call([1, 2, 3, 4], exclusions: [[1, 2]]) # => { 1 => 3, 3 => 2, ... }
  #
  # Un tirage valide est un couplage parfait du graphe biparti donneurs → receveurs privé des
  # auto-tirages et des exclusions. On tire d'abord des permutations au hasard (rejet : chaque
  # tirage valide est alors équiprobable) ; si les contraintes sont trop serrées pour tomber
  # dessus, on cherche un couplage par chemins augmentants (Kuhn) sur des listes mélangées :
  # toujours aléatoire, et la réponse « impossible » est exacte.
  class Derangement
    MIN_PARTICIPANTS = 3
    RANDOM_ATTEMPTS = 200

    class Error < StandardError; end
    # Moins de 3 participants : à 2, chacun saurait qui l'a tiré.
    class NotEnoughParticipants < Error; end
    # Les exclusions ne laissent aucun tirage possible.
    class Impossible < Error; end

    def self.call(participant_ids, exclusions: [], random: Random.new)
      new(participant_ids, exclusions, random).call
    end

    def initialize(participant_ids, exclusions, random)
      @ids = participant_ids.uniq
      @random = random
      @excluded = Set.new
      exclusions.each do |a, b|
        @excluded << [a, b] << [b, a]
      end
    end

    def call
      raise NotEnoughParticipants if @ids.size < MIN_PARTICIPANTS

      by_rejection || by_matching || raise(Impossible)
    end

    private

    def allowed?(giver, receiver)
      giver != receiver && @excluded.exclude?([giver, receiver])
    end

    def by_rejection
      RANDOM_ATTEMPTS.times do
        pairs = @ids.zip(@ids.shuffle(random: @random)).to_h
        return pairs if pairs.all? { |giver, receiver| allowed?(giver, receiver) }
      end
      nil
    end

    def by_matching
      candidates = @ids.index_with { |giver| @ids.select { |r| allowed?(giver, r) }.shuffle(random: @random) }
      giver_of = {} # receveur => donneur
      @ids.shuffle(random: @random).each do |giver|
        return nil unless assigned?(giver, candidates, giver_of, Set.new)
      end
      giver_of.invert
    end

    # Trouve un receveur libre pour `giver` (chemin augmentant), quitte à réattribuer un receveur
    # déjà pris ; met à jour `giver_of` et renvoie true si c'est possible.
    def assigned?(giver, candidates, giver_of, visited)
      candidates[giver].each do |receiver|
        next unless visited.add?(receiver)

        if giver_of[receiver].nil? || assigned?(giver_of[receiver], candidates, giver_of, visited)
          giver_of[receiver] = giver
          return true
        end
      end
      false
    end
  end
end

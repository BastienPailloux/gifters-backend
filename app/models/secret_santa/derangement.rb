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
  # toujours aléatoire, et la réponse « impossible » est exacte. Enfin un tirage dont une cible se
  # déduirait des réglages est refusé (Predictable).
  class Derangement
    MIN_PARTICIPANTS = 3
    RANDOM_ATTEMPTS = 200

    class Error < StandardError; end
    # Moins de 3 participants : à 2, chacun saurait qui l'a tiré.
    class NotEnoughParticipants < Error; end
    # Les exclusions ne laissent aucun tirage possible.
    class Impossible < Error; end
    # Une cible au moins se déduirait des réglages (un seul receveur possible pour un donneur,
    # dans tous les tirages valides) : l'admin qui les a faits connaîtrait des paires.
    class Predictable < Error; end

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

      pairs = by_rejection || by_matching || raise(Impossible)
      raise Predictable if predictable?(pairs)

      pairs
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

    # Chaque donneur a déjà une cible possible (celle de `pairs`) ; il lui en faut une seconde,
    # c'est-à-dire un autre receveur avec lequel un tirage complet reste possible.
    def predictable?(pairs)
      @ids.any? do |giver|
        others = @ids.select { |receiver| receiver != pairs[giver] && allowed?(giver, receiver) }
        others.none? { |receiver| feasible_with?(giver, receiver) }
      end
    end

    def feasible_with?(giver, receiver)
      candidates = @ids.index_with { |g| g == giver ? [receiver] : @ids.select { |r| allowed?(g, r) } }
      giver_of = {}
      @ids.all? { |g| assigned?(g, candidates, giver_of, Set.new) }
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

# frozen_string_literal: true

require 'rails_helper'

# Tirage au sort (GIF-12) : dérangement aléatoire qui respecte les exclusions.
RSpec.describe SecretSanta::Derangement do
  def draw(ids, exclusions: [], seed: 1)
    described_class.call(ids, exclusions: exclusions, random: Random.new(seed))
  end

  it 'gives exactly one target to each participant, and each participant receives once' do
    pairs = draw([1, 2, 3, 4, 5])

    expect(pairs.keys).to contain_exactly(1, 2, 3, 4, 5)
    expect(pairs.values).to contain_exactly(1, 2, 3, 4, 5)
  end

  it 'never lets anyone draw themselves' do
    100.times do |seed|
      pairs = draw((1..6).to_a, seed: seed)
      expect(pairs).to(be_none { |giver, receiver| giver == receiver })
    end
  end

  it 'respects exclusions in both directions (a couple never draws each other)' do
    100.times do |seed|
      pairs = draw([1, 2, 3, 4], exclusions: [[1, 2]], seed: seed)
      expect(pairs[1]).not_to eq 2
      expect(pairs[2]).not_to eq 1
    end
  end

  it 'respects several exclusions at once' do
    exclusions = [[1, 2], [3, 4], [1, 5]]
    100.times do |seed|
      pairs = draw((1..6).to_a, exclusions: exclusions, seed: seed)
      exclusions.each do |a, b|
        expect(pairs[a]).not_to eq b
        expect(pairs[b]).not_to eq a
      end
    end
  end

  it 'is random: different seeds give different draws' do
    results = (1..20).map { |seed| draw((1..6).to_a, seed: seed) }
    expect(results.uniq.size).to be > 1
  end

  # Sinon les réglages trahiraient le résultat, à l'admin qui les a faits par exemple.
  describe 'predictable draws' do
    it 'refuses a draw left with a single possibility' do
      # 1 et 2 ne peuvent offrir qu'à 3 ou 4 ; 3 et 4 qu'à 1 ou 2, et 1 ↛ 4, 2 ↛ 3.
      expect { draw([1, 2, 3, 4], exclusions: [[1, 2], [3, 4], [1, 4], [2, 3]]) }
        .to raise_error(SecretSanta::Derangement::Predictable)
    end

    it 'refuses a draw where one target can be deduced (a parent, two children and one other person)' do
      expect { draw([1, 2, 3, 4], exclusions: [[1, 2], [1, 3]]) }.to raise_error(SecretSanta::Derangement::Predictable)
    end

    it 'accepts draws where every participant has at least two possible targets' do
      expect { draw([1, 2, 3]) }.not_to raise_error
      expect { draw([1, 2, 3, 4], exclusions: [[1, 2], [3, 4]]) }.not_to raise_error
      expect { draw([1, 2, 3, 4, 5], exclusions: [[1, 2], [1, 3], [4, 5]]) }.not_to raise_error
    end
  end

  context 'when random permutations never satisfy the constraints (matching fallback)' do
    before { stub_const("#{described_class}::RANDOM_ATTEMPTS", 0) }

    it 'still finds a valid draw' do
      exclusions = [[1, 2], [3, 4]]
      50.times do |seed|
        pairs = draw((1..6).to_a, exclusions: exclusions, seed: seed)
        expect(pairs.values).to contain_exactly(*1..6)
        expect(pairs).to(be_none { |g, r| g == r || exclusions.include?([g, r].sort) })
      end
    end

    it 'still detects the impossible case' do
      expect { draw([1, 2, 3], exclusions: [[1, 2]]) }.to raise_error(SecretSanta::Derangement::Impossible)
    end
  end

  it 'raises Impossible for 3 people of whom 2 form an excluded couple' do
    expect { draw([1, 2, 3], exclusions: [[1, 2]]) }
      .to raise_error(SecretSanta::Derangement::Impossible)
  end

  it 'raises Impossible when someone is excluded with everybody else' do
    expect { draw([1, 2, 3, 4], exclusions: [[1, 2], [1, 3], [1, 4]]) }
      .to raise_error(SecretSanta::Derangement::Impossible)
  end

  it 'raises NotEnoughParticipants below 3 participants' do
    expect { draw([1, 2]) }.to raise_error(SecretSanta::Derangement::NotEnoughParticipants)
    expect { draw([1]) }.to raise_error(SecretSanta::Derangement::NotEnoughParticipants)
  end

  it 'ignores duplicate participants and exclusions about non participants' do
    pairs = draw([1, 2, 3, 3], exclusions: [[1, 99]])
    expect(pairs.keys).to contain_exactly(1, 2, 3)
  end

  it 'stays fast for a large circle with many exclusions' do
    ids = (1..40).to_a
    couples = ids.each_slice(2).to_a
    expect { Timeout.timeout(2) { draw(ids, exclusions: couples) } }.not_to raise_error
  end
end

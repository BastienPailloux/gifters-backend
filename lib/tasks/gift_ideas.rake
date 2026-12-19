namespace :gift_ideas do
  desc 'Compte les idées cadeaux par statut (à lancer avant / après la migration des statuts)'
  task status_report: :environment do
    GiftIdea.group(:status).order(:status).count.each do |status, count|
      puts "#{status}: #{count}"
    end
    puts "with_buyer: #{GiftIdea.where.not(buyer_id: nil).count}"
    puts "total: #{GiftIdea.count}"
  end

  desc 'Convertit les statuts hérités écrits pendant le déploiement (proposed -> available, buying -> reserved)'
  task normalize_legacy_statuses: :environment do
    # Idempotent ; updated_at n'est pas touché (le destinataire ne doit rien voir changer).
    { 'proposed' => 'available', 'buying' => 'reserved' }.each do |legacy, current|
      count = GiftIdea.where(status: legacy).update_all(status: current) # rubocop:disable Rails/SkipsModelValidations
      puts "#{legacy} -> #{current}: #{count}"
    end
  end
end

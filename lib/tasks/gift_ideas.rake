namespace :gift_ideas do
  desc 'Compte les idées cadeaux par statut (à lancer avant / après la migration des statuts)'
  task status_report: :environment do
    GiftIdea.group(:status).order(:status).count.each do |status, count|
      puts "#{status}: #{count}"
    end
    puts "with_buyer: #{GiftIdea.where.not(buyer_id: nil).count}"
    puts "total: #{GiftIdea.count}"
  end
end

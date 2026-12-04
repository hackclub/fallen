namespace :xp do
  desc "Reprice XP made past the final stage before it was earned at the base rate (XpBaseRate). APPLY=1 writes it."
  task base_rate: :environment do
    apply = ENV["APPLY"] == "1"
    taken = 0
    User.where(xp: Evolution::STAGE_XP.last..).order(xp: :desc).each do |user|
      changes = XpBaseRate.changes(user)
      next if changes.empty?

      before = user.xp
      lost = changes.sum(&:taken)
      XpBaseRate.apply!(user, changes) if apply
      taken += lost
      puts "#{user.public_id} #{before} -> #{before - lost} (-#{lost}, #{changes.size} entries)"
    end
    puts "#{apply ? "Took" : "Would take"} #{taken} XP"
  end
end

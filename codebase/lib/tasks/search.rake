namespace :search do
  desc "Rebuild every search document (after a weighting change or a vocabulary merge)"
  task rebuild: :environment do
    puts "Rebuilding search documents..."
    Search::DocumentBuilder.rebuild_all(io: $stdout)
    puts "Done."
  end
end

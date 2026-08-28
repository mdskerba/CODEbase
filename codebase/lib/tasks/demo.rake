namespace :db do
  namespace :demo do
    desc "Create synthetic demo people and projects (never in production)"
    task seed: :environment do
      require Rails.root.join("db/seeds/demo")

      puts "Seeding demo content..."
      Seeds::Demo.call
    end

    desc "Create named accounts you can sign in as, and print their sign-in links"
    task accounts: :environment do
      require Rails.root.join("db/seeds/test_accounts")

      puts "Creating test accounts..."
      people = Seeds::TestAccounts.call

      next if people.empty?

      puts "\nSign in without any email, at http://localhost:3000/dev/sign-in"
      puts "Or paste one of these one-shot magic links (valid 15 minutes):\n\n"
      people.each do |person|
        puts "  #{person.full_name}"
        puts "  #{Seeds::TestAccounts.magic_link_url(person)}\n\n"
      end
      puts "Requesting a link from the sign-in form works too — in development"
      puts "mail is captured at http://localhost:3000/dev/mails, never sent."
    end

    desc "Link your own email to an account on this machine: db:demo:link[you@code.berlin,Your Name]"
    task :link, %i[email full_name] => :environment do |_task, args|
      require Rails.root.join("db/seeds/test_accounts")

      if args[:email].blank?
        abort 'Usage: bin/rails "db:demo:link[you@code.berlin,Your Name]"'
      end

      person = Seeds::TestAccounts.link!(email: args[:email], full_name: args[:full_name])

      puts "\nSign in with that address at http://localhost:3000/sign-in — in"
      puts "development the mail is captured at http://localhost:3000/dev/mails,"
      puts "it is never sent to the real inbox. Or skip the round trip:\n\n"
      puts "  #{Seeds::TestAccounts.magic_link_url(person)}\n\n"
    end

    desc "Remove everything flagged demo_record"
    task purge: :environment do
      require Rails.root.join("db/seeds/demo")

      puts "Purging demo content..."
      Seeds::Demo.purge
    end
  end
end

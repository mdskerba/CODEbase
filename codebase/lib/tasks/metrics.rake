namespace :metrics do
  desc "§7 leading indicators (weeks 1-8). Optionally ELIGIBLE_STUDENTS=457"
  task leading: :environment do
    eligible = ENV["ELIGIBLE_STUDENTS"]&.to_i
    window = (ENV["WINDOW_DAYS"] || 60).to_i.days

    puts "\nLeading indicators — trailing #{window.inspect}"
    puts "=" * 78

    Metrics::Leading.new(window: window, eligible_students: eligible).call.each do |metric|
      value = metric.value.nil? ? "—" : "#{metric.value}#{metric.unit == '%' ? '%' : " #{metric.unit}"}"
      status = verdict(metric)

      puts format("%-46s %14s  %s", metric.label, value, status)
      puts format("%-46s %14s", "", "target #{metric.target} / stretch #{metric.stretch}")
      puts "  note: #{metric.note}" if metric.note
      puts
    end

    puts "Targets are hypotheses, not commitments. Being wrong about them is"
    puts "informative rather than a failure (PRD §7)."
    puts
  end

  desc "§7 lagging indicators (months 3-12), plus the kill criteria"
  task lagging: :environment do
    puts "\nLagging indicators"
    puts "=" * 78

    Metrics::Lagging.new.call.each do |metric|
      value = metric.value.nil? ? "—" : "#{metric.value}#{metric.unit == '%' ? '%' : " #{metric.unit}"}"

      puts format("%-50s %14s  %s", metric.label, value, verdict(metric))
      puts format("%-50s %14s", "", "target #{metric.target} / stretch #{metric.stretch}")
      puts "  note: #{metric.note}" if metric.note
      puts
    end
  end

  desc "§7 kill criteria. Run this at month six and believe the answer."
  task kill_criteria: :environment do
    eligible = ENV["ELIGIBLE_STUDENTS"]&.to_i
    result = Metrics::Lagging.new.kill_criteria(eligible_students: eligible)

    puts "\nKill criteria (PRD §7)"
    puts "=" * 78
    puts <<~PREAMBLE

      These thresholds were written down before launch, deliberately, so that
      the decision would not be made by someone emotionally invested in the
      answer. If any is breached at month six: stop feature work, and either
      pivot to the project-archive framing or shut down cleanly.

    PREAMBLE

    if result.breached
      puts "BREACHED:"
      result.reasons.each { |reason| puts "  - #{reason}" }
      puts
      puts "A clean shutdown is a better outcome than a zombie directory."
    else
      puts "Not breached on the data available."
      puts "(A criterion with no data is not the same as a criterion that passed.)"
    end

    puts
    puts "Thresholds: profile creation >= 20%, 90-day return >= 15%, relay send rate >= 3%."
    puts
  end

  def verdict(metric)
    return "no data" if metric.value.nil?

    # Zero-result rate is the one metric where lower is better.
    lower_is_better = metric.key == :zero_result_rate

    hit_stretch = lower_is_better ? metric.value <= metric.stretch : metric.value >= metric.stretch
    hit_target = lower_is_better ? metric.value <= metric.target : metric.value >= metric.target

    return "stretch" if hit_stretch
    return "on target" if hit_target

    "below target"
  end
end

# The outcome of reviewing one item at a given time, for each possible rating.
class Scheduler::Review
  State = Scheduler::State
  AGAIN, HARD, GOOD, EASY = 1, 2, 3, 4

  def initialize(state, now, fuzz: true)
    @state = state
    @now = now.in_time_zone
    @fuzz = fuzz
    @elapsed_days = state.state == State::NEW || state.last_review_at.nil? ? 0 : (@now.to_date - state.last_review_at.in_time_zone.to_date).to_i
    memory = { stability: state.stability, difficulty: state.difficulty } unless state.state == State::NEW
    @next_states = Scheduler.fsrs.next_states(memory, Scheduler::RETENTION, @elapsed_days)
  end

  def result(rating)
    results.fetch(rating)
  end

  private

  def results
    @results ||= @state.state == State::REVIEW ? review_results : Scheduler::RATINGS.index_with { learning_result(it) }
  end

  # New, learning and relearning cards walk through the steps, then graduate.
  def learning_result(rating)
    card = base(rating)
    delay, step = learning_step(rating)
    if delay
      card.state = @state.state == State::NEW ? State::LEARNING : @state.state
      card.learning_steps = step
      card.scheduled_days = 0
      card.due = @now + delay
    else
      graduate(card, interval(rating))
    end
    card
  end

  def review_results
    hard = interval(HARD)
    good = interval(GOOD)
    hard = [ hard, good ].min
    good = [ good, hard + 1 ].max
    easy = [ interval(EASY), good + 1 ].max

    again = base(AGAIN)
    again.state = State::RELEARNING
    again.lapses += 1
    again.learning_steps = 0
    again.scheduled_days = 0
    again.due = @now + Scheduler::RELEARNING_STEPS.first

    { AGAIN => again, HARD => graduate(base(HARD), hard), GOOD => graduate(base(GOOD), good), EASY => graduate(base(EASY), easy) }
  end

  def base(rating)
    next_state = @next_states.fetch(%i[again hard good easy][rating - 1])
    @state.dup.tap do |card|
      card.stability = next_state[:stability]
      card.difficulty = next_state[:difficulty]
      card.elapsed_days = @elapsed_days
      card.last_review_at = @now
      card.reps += 1
    end
  end

  def graduate(card, days)
    card.state = State::REVIEW
    card.learning_steps = 0
    card.scheduled_days = days
    card.due = @now + days.days
    card
  end

  # [delay, next_step] while the card stays in (re)learning, nil once it graduates.
  def learning_step(rating)
    steps = @state.state == State::RELEARNING ? Scheduler::RELEARNING_STEPS : Scheduler::LEARNING_STEPS
    current = [ @state.learning_steps.to_i, steps.length - 1 ].min
    case rating
    when AGAIN then [ steps.first, 0 ]
    when HARD then [ (steps.length == 1 ? steps.first * 1.5 : (steps[0] + steps[1]) / 2.0).in_minutes.round.minutes, current ]
    when GOOD then steps[current + 1] && [ steps[current + 1], current + 1 ]
    end
  end

  def interval(rating)
    days = @next_states.fetch(%i[again hard good easy][rating - 1])[:interval].round.clamp(1, Scheduler::MAXIMUM_INTERVAL)
    @fuzz ? fuzzed(days) : days
  end

  FUZZ_RANGES = [ [ 2.5, 7.0, 0.15 ], [ 7.0, 20.0, 0.1 ], [ 20.0, Float::INFINITY, 0.05 ] ].freeze

  # Spreads due dates so cards learned together don't stay due together (ts-fsrs ranges).
  def fuzzed(days)
    return days if days < 2.5
    delta = 1.0 + FUZZ_RANGES.sum { |start, finish, factor| factor * ([ days, finish ].min - start).clamp(0.0..) }
    min = [ 2, (days - delta).round ].max
    max = [ (days + delta).round, Scheduler::MAXIMUM_INTERVAL ].min
    min = [ min, @elapsed_days + 1 ].max if days > @elapsed_days
    min = [ min, max ].min
    random.rand(min..max)
  end

  # Seeded per review, so the preview shown before rating matches the stored result.
  def random
    @random ||= Random.new(Zlib.crc32("#{@now.to_i}/#{@state.reps}/#{@state.stability}"))
  end
end

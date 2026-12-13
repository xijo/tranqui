module EnvHelpers
  def with_env(name, value)
    previous = ENV[name]
    ENV[name] = value
    yield
  ensure
    ENV[name] = previous
  end
end

RSpec.configure { it.include EnvHelpers }

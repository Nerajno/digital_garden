require_relative "test_helper"

class SmokeTest < Minitest::Test
  def test_harness_runs
    assert_equal 2, 1 + 1
  end
end

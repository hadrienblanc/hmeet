require "test_helper"

class ByteRangeTest < ActiveSupport::TestCase
  test "returns nil for nil header" do
    assert_nil ByteRange.parse(nil, 1000)
  end

  test "parses full range" do
    range = ByteRange.parse("bytes=0-499", 1000)
    assert_equal 0, range.start_byte
    assert_equal 499, range.end_byte
    assert_equal 500, range.length
    assert range.satisfiable?
  end

  test "parses open-ended range" do
    range = ByteRange.parse("bytes=500-", 1000)
    assert_equal 500, range.start_byte
    assert_equal 999, range.end_byte
    assert_equal 500, range.length
  end

  test "clamps end_byte to file size" do
    range = ByteRange.parse("bytes=0-99999", 1000)
    assert_equal 999, range.end_byte
  end

  test "clamps negative start to 0" do
    range = ByteRange.parse("bytes=-10-500", 1000)
    assert_equal 0, range.start_byte
  end

  test "clamps start_byte to file size" do
    range = ByteRange.parse("bytes=99999-100000", 1000)
    assert_equal 999, range.start_byte
    assert_equal 999, range.end_byte
  end

  test "content_range_header format" do
    range = ByteRange.parse("bytes=0-499", 1000)
    assert_equal "bytes 0-499/1000", range.content_range_header
  end

  test "satisfiable? true for valid range" do
    range = ByteRange.parse("bytes=100-200", 1000)
    assert range.satisfiable?
  end

  test "handles empty file without raising" do
    assert_nothing_raised do
      range = ByteRange.parse("bytes=0-100", 0)
      assert_not range.satisfiable?
    end
  end

  test "satisfiable? false when file_size is 0" do
    range = ByteRange.parse("bytes=0-", 0)
    assert_not range.satisfiable?
  end

  test "malformed range defaults to 0" do
    range = ByteRange.parse("bytes=abc-def", 1000)
    assert_equal 0, range.start_byte
    assert_equal 0, range.end_byte
  end
end

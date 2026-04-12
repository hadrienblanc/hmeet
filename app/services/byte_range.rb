# Parses an HTTP Range header and clamps it to a file size.
# Returns nil if the range is unsatisfiable (start > end).
class ByteRange
  attr_reader :start_byte, :end_byte, :file_size

  def self.parse(header, file_size)
    return nil unless header

    range = header.gsub("bytes=", "").split("-")
    new(
      raw_start: range[0],
      raw_end: range[1],
      file_size: file_size
    )
  end

  def initialize(raw_start:, raw_end:, file_size:)
    @file_size = file_size
    @start_byte = [ raw_start.to_i, 0 ].max
    @end_byte = raw_end.present? ? raw_end.to_i : file_size - 1

    # Clamp only when file is non-empty; clamp(0, -1) would raise
    if file_size.positive?
      max_byte = file_size - 1
      @start_byte = @start_byte.clamp(0, max_byte)
      @end_byte = @end_byte.clamp(0, max_byte)
    end
  end

  def satisfiable?
    file_size.positive? && start_byte <= end_byte
  end

  def length
    end_byte - start_byte + 1
  end

  def content_range_header
    "bytes #{start_byte}-#{end_byte}/#{file_size}"
  end
end

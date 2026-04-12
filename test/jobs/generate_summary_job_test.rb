require "test_helper"

class GenerateSummaryJobTest < ActiveSupport::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
    @participant = participants(:host_one)
  end

  test "generates summary from whisper transcript" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: "On a discuté du projet. Il faut finir la feature login."
    )

    stub = ->(_) { { summary: "Discussion projet", todos: ["Finir login"] } }
    stub_class_method(SummaryService, :generate, stub) do
      GenerateSummaryJob.perform_now(recording.id)
    end

    recording.reload
    assert_equal "Discussion projet", recording.summary
    assert_equal "Finir login", recording.todos
  end

  test "generates summary from live segments when no whisper transcript" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: nil
    )

    recording.transcript_segments.create!(
      participant: @participant,
      text: "Bonjour",
      source: :live,
      started_at: 0
    )

    received_transcript = nil
    stub = ->(transcript) {
      received_transcript = transcript
      { summary: "Salutations", todos: [] }
    }
    stub_class_method(SummaryService, :generate, stub) do
      GenerateSummaryJob.perform_now(recording.id)
    end

    assert_includes received_transcript, "Bonjour"
    recording.reload
    assert_equal "Salutations", recording.summary
    assert_nil recording.todos
  end

  test "does nothing when no transcript available" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: nil
    )

    stub = ->(_) { raise "Should not be called" }
    stub_class_method(SummaryService, :generate, stub) do
      GenerateSummaryJob.perform_now(recording.id)
    end

    recording.reload
    assert_nil recording.summary
    assert_nil recording.todos
  end

  test "handles SummaryError gracefully" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: "Some content"
    )

    stub = ->(_) { raise SummaryService::SummaryError, "API error" }
    stub_class_method(SummaryService, :generate, stub) do
      assert_nothing_raised do
        GenerateSummaryJob.perform_now(recording.id)
      end
    end

    recording.reload
    assert_nil recording.summary
  end

  test "empty todos array stored as nil" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_empty_todos",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: "Short meeting"
    )

    stub = ->(_) { { summary: "Brief meeting", todos: [] } }
    stub_class_method(SummaryService, :generate, stub) do
      GenerateSummaryJob.perform_now(recording.id)
    end

    recording.reload
    assert_equal "Brief meeting", recording.summary
    assert_nil recording.todos
  end

  test "joins multiple todos with newlines" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: "Meeting content"
    )

    stub = ->(_) { { summary: "Summary", todos: ["Task 1", "Task 2", "Task 3"] } }
    stub_class_method(SummaryService, :generate, stub) do
      GenerateSummaryJob.perform_now(recording.id)
    end

    recording.reload
    assert_equal "Task 1\nTask 2\nTask 3", recording.todos
  end
end

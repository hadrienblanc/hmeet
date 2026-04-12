# Shared authorization logic for room channels.
# Requires an @room instance variable and a connection identified
# by current_participant_ids.
module ParticipantAuthorization
  extend ActiveSupport::Concern

  private

  def find_authorized_participant(participant_id)
    participant = @room.participants.find_by(id: participant_id)
    return unless participant&.accepted?
    return unless current_participant_ids.include?(participant.id)

    participant
  end
end

module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_participant_ids

    def connect
      self.current_participant_ids = find_participant_ids
      reject_unauthorized_connection if current_participant_ids.empty?
    end

    private

    def find_participant_ids
      ids = []

      if (user = env["warden"]&.user)
        ids.concat(Participant.where(user: user).pluck(:id))
      end

      request.session.each do |key, value|
        ids << value.to_i if key.to_s.start_with?("participant_")
      end

      ids.uniq
    end
  end
end

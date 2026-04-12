# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_04_12_140000) do
  create_table "chat_messages", force: :cascade do |t|
    t.integer "room_id", null: false
    t.integer "participant_id", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["participant_id"], name: "index_chat_messages_on_participant_id"
    t.index ["room_id"], name: "index_chat_messages_on_room_id"
  end

  create_table "participants", force: :cascade do |t|
    t.integer "room_id", null: false
    t.integer "user_id"
    t.datetime "joined_at"
    t.datetime "left_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status", default: 0, null: false
    t.boolean "host", default: false, null: false
    t.string "guest_name"
    t.string "session_token"
    t.index ["room_id", "status"], name: "index_participants_on_room_id_and_status"
    t.index ["room_id", "user_id"], name: "index_participants_on_room_id_and_user_id_unique", unique: true, where: "user_id IS NOT NULL"
    t.index ["room_id"], name: "index_participants_on_room_id"
    t.index ["session_token"], name: "index_participants_on_session_token", unique: true, where: "session_token IS NOT NULL"
    t.index ["user_id"], name: "index_participants_on_user_id"
  end

  create_table "recordings", force: :cascade do |t|
    t.integer "room_id", null: false
    t.string "egress_id"
    t.string "file_path"
    t.text "transcript"
    t.integer "status"
    t.datetime "started_at"
    t.datetime "ended_at"
    t.integer "duration"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "summary"
    t.text "todos"
    t.index ["room_id", "status"], name: "index_recordings_on_room_id_and_status"
    t.index ["room_id"], name: "index_recordings_on_room_id"
  end

  create_table "rooms", force: :cascade do |t|
    t.string "name"
    t.string "code"
    t.datetime "started_at"
    t.datetime "ended_at"
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_rooms_on_code", unique: true
    t.index ["user_id"], name: "index_rooms_on_user_id"
  end

  create_table "transcript_segments", force: :cascade do |t|
    t.integer "recording_id", null: false
    t.integer "participant_id", null: false
    t.text "text"
    t.decimal "started_at"
    t.integer "source"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["participant_id"], name: "index_transcript_segments_on_participant_id"
    t.index ["recording_id"], name: "index_transcript_segments_on_recording_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "admin", default: false, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "chat_messages", "participants"
  add_foreign_key "chat_messages", "rooms"
  add_foreign_key "participants", "rooms"
  add_foreign_key "participants", "users"
  add_foreign_key "recordings", "rooms"
  add_foreign_key "rooms", "users"
  add_foreign_key "transcript_segments", "participants"
  add_foreign_key "transcript_segments", "recordings"
end

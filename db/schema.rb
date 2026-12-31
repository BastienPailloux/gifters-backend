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

ActiveRecord::Schema[8.1].define(version: 2026_12_20_140100) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "activities", force: :cascade do |t|
    t.bigint "actor_id", null: false
    t.string "verb", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.bigint "group_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_activities_on_actor_id"
    t.index ["created_at"], name: "index_activities_on_created_at"
    t.index ["group_id"], name: "index_activities_on_group_id"
    t.index ["subject_type", "subject_id"], name: "index_activities_on_subject"
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "gift_idea_id", null: false
    t.bigint "user_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gift_idea_id", "created_at", "id"], name: "index_comments_on_gift_idea_id_and_created_at_and_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "contributions", force: :cascade do |t|
    t.bigint "gift_idea_id", null: false
    t.bigint "user_id", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gift_idea_id", "user_id"], name: "index_contributions_on_gift_idea_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_contributions_on_user_id"
    t.check_constraint "amount > 0::numeric", name: "contributions_amount_positive"
  end

  create_table "gift_ideas", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.decimal "price"
    t.string "link"
    t.string "image_url"
    t.bigint "created_by_id", null: false
    t.string "status", default: "available", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "buyer_id"
    t.bigint "occasion_id"
    t.string "desire_level"
    t.boolean "group_gift_allowed", default: false, null: false
    t.text "note"
    t.string "merchant"
    t.boolean "price_is_approximate", default: false, null: false
    t.string "kind", default: "object", null: false
    t.decimal "goal_amount", precision: 10, scale: 2
    t.index ["buyer_id"], name: "index_gift_ideas_on_buyer_id"
    t.index ["created_by_id"], name: "index_gift_ideas_on_created_by_id"
    t.index ["occasion_id"], name: "index_gift_ideas_on_occasion_id"
  end

  create_table "gift_recipients", force: :cascade do |t|
    t.bigint "gift_idea_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gift_idea_id", "user_id"], name: "index_gift_recipients_on_gift_idea_id_and_user_id", unique: true
    t.index ["gift_idea_id"], name: "index_gift_recipients_on_gift_idea_id"
    t.index ["user_id"], name: "index_gift_recipients_on_user_id"
  end

  create_table "groups", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "identities", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.string "email"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_identities_on_provider_and_uid", unique: true
    t.index ["user_id", "provider"], name: "index_identities_on_user_id_and_provider", unique: true
  end

  create_table "invitations", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "group_id", null: false
    t.bigint "created_by_id", null: false
    t.string "role", default: "member", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "code", null: false
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "renewal_requested_at"
    t.index ["code"], name: "index_invitations_on_code", unique: true
    t.index ["created_by_id"], name: "index_invitations_on_created_by_id"
    t.index ["group_id"], name: "index_invitations_on_group_id"
    t.index ["token"], name: "index_invitations_on_token", unique: true
  end

  create_table "jwt_denylists", force: :cascade do |t|
    t.string "jti"
    t.datetime "exp"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["jti"], name: "index_jwt_denylists_on_jti"
  end

  create_table "list_share_links", force: :cascade do |t|
    t.bigint "owner_id", null: false
    t.bigint "created_by_id", null: false
    t.string "token", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_list_share_links_on_created_by_id"
    t.index ["owner_id"], name: "index_list_share_links_on_owner_id"
    t.index ["token"], name: "index_list_share_links_on_token", unique: true
  end

  create_table "magic_link_tokens", force: :cascade do |t|
    t.bigint "user_id"
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.bigint "invitation_id"
    t.index ["invitation_id"], name: "index_magic_link_tokens_on_invitation_id"
    t.index ["token_digest"], name: "index_magic_link_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_magic_link_tokens_on_user_id"
    t.check_constraint "user_id IS NOT NULL OR email IS NOT NULL", name: "magic_link_tokens_user_or_email"
  end

  create_table "memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "group_id", null: false
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_memberships_on_group_id"
    t.index ["user_id"], name: "index_memberships_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.string "key", null: false
    t.string "subject_type"
    t.bigint "subject_id"
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["subject_type", "subject_id"], name: "index_notifications_on_subject"
    t.index ["user_id", "key"], name: "index_notifications_on_user_id_and_key", unique: true
    t.index ["user_id", "kind", "created_at"], name: "index_notifications_on_user_id_and_kind_and_created_at"
  end

  create_table "occasion_participants", force: :cascade do |t|
    t.bigint "occasion_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["occasion_id", "user_id"], name: "index_occasion_participants_on_occasion_id_and_user_id", unique: true
    t.index ["occasion_id"], name: "index_occasion_participants_on_occasion_id"
    t.index ["user_id"], name: "index_occasion_participants_on_user_id"
  end

  create_table "occasions", force: :cascade do |t|
    t.bigint "group_id", null: false
    t.string "kind", null: false
    t.string "title"
    t.date "date", null: false
    t.bigint "celebrated_user_id"
    t.decimal "budget", precision: 10, scale: 2
    t.boolean "auto_generated", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "secret_santa", default: false, null: false
    t.datetime "drawn_at"
    t.index ["celebrated_user_id"], name: "index_occasions_on_celebrated_user_id"
    t.index ["date"], name: "index_occasions_on_date"
    t.index ["group_id", "celebrated_user_id", "date"], name: "index_occasions_auto_birthdays_unique", unique: true, where: "auto_generated"
    t.index ["group_id"], name: "index_occasions_on_group_id"
  end

  create_table "secret_santa_assignments", force: :cascade do |t|
    t.bigint "occasion_id", null: false
    t.bigint "giver_id", null: false
    t.bigint "receiver_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["giver_id"], name: "index_secret_santa_assignments_on_giver_id"
    t.index ["occasion_id", "giver_id"], name: "index_secret_santa_assignments_on_occasion_id_and_giver_id", unique: true
    t.index ["occasion_id", "receiver_id"], name: "index_secret_santa_assignments_on_occasion_id_and_receiver_id", unique: true
    t.index ["receiver_id"], name: "index_secret_santa_assignments_on_receiver_id"
    t.check_constraint "giver_id <> receiver_id", name: "secret_santa_no_self_draw"
  end

  create_table "secret_santa_exclusions", force: :cascade do |t|
    t.bigint "occasion_id", null: false
    t.bigint "user_id", null: false
    t.bigint "excluded_user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["excluded_user_id"], name: "index_secret_santa_exclusions_on_excluded_user_id"
    t.index ["occasion_id", "user_id", "excluded_user_id"], name: "index_secret_santa_exclusions_unique", unique: true
    t.index ["user_id"], name: "index_secret_santa_exclusions_on_user_id"
    t.check_constraint "user_id < excluded_user_id", name: "secret_santa_exclusions_ordered"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.binary "payload", null: false
    t.datetime "created_at", null: false
    t.bigint "channel_hash", null: false
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email"
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "name", null: false
    t.date "birthday"
    t.string "gender"
    t.string "phone_number"
    t.string "address"
    t.string "city"
    t.string "state"
    t.string "zip_code"
    t.string "country"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale"
    t.boolean "newsletter_subscription", default: false, null: false
    t.bigint "parent_id"
    t.string "account_type", default: "standard", null: false
    t.boolean "password_set", default: true, null: false
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "contact_email"
    t.boolean "notify_occasion_reminders", default: true, null: false
    t.boolean "notify_new_wishes", default: true, null: false
    t.boolean "notify_discussions", default: true, null: false
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["newsletter_subscription"], name: "index_users_on_newsletter_subscription"
    t.index ["parent_id"], name: "index_users_on_parent_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "activities", "groups", on_delete: :cascade
  add_foreign_key "activities", "users", column: "actor_id", on_delete: :cascade
  add_foreign_key "comments", "gift_ideas", on_delete: :cascade
  add_foreign_key "comments", "users", on_delete: :cascade
  add_foreign_key "contributions", "gift_ideas", on_delete: :cascade
  add_foreign_key "contributions", "users", on_delete: :cascade
  add_foreign_key "gift_ideas", "occasions"
  add_foreign_key "gift_ideas", "users", column: "buyer_id"
  add_foreign_key "gift_ideas", "users", column: "created_by_id"
  add_foreign_key "gift_recipients", "gift_ideas"
  add_foreign_key "gift_recipients", "users"
  add_foreign_key "identities", "users", on_delete: :cascade
  add_foreign_key "invitations", "groups"
  add_foreign_key "invitations", "users", column: "created_by_id"
  add_foreign_key "list_share_links", "users", column: "created_by_id"
  add_foreign_key "list_share_links", "users", column: "owner_id"
  add_foreign_key "magic_link_tokens", "invitations", on_delete: :nullify
  add_foreign_key "magic_link_tokens", "users", on_delete: :cascade
  add_foreign_key "memberships", "groups"
  add_foreign_key "memberships", "users"
  add_foreign_key "notifications", "users", on_delete: :cascade
  add_foreign_key "occasion_participants", "occasions"
  add_foreign_key "occasion_participants", "users"
  add_foreign_key "occasions", "groups"
  add_foreign_key "occasions", "users", column: "celebrated_user_id"
  add_foreign_key "secret_santa_assignments", "occasions", on_delete: :cascade
  add_foreign_key "secret_santa_assignments", "users", column: "giver_id", on_delete: :cascade
  add_foreign_key "secret_santa_assignments", "users", column: "receiver_id", on_delete: :cascade
  add_foreign_key "secret_santa_exclusions", "occasions", on_delete: :cascade
  add_foreign_key "secret_santa_exclusions", "users", column: "excluded_user_id", on_delete: :cascade
  add_foreign_key "secret_santa_exclusions", "users", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "users", "users", column: "parent_id"
end

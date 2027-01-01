require "test_helper"

# Every page has a query budget. A page that grows past it is loading more on each change until it is slow;
# fix the page (preload, grouped aggregate, defer, paginate) rather than raising the number. Fixtures are small,
# so these counts must not depend on how many records exist: an N+1 shows up as a count that grows with data.
class QueryBudgetTest < ActionDispatch::IntegrationTest
  test "guest pages" do
    assert_query_budget(2) { get root_path }
    assert_query_budget(1) { get dev_path }
    assert_query_budget(0) { get workshop_rsvp_path }
    assert_query_budget(0) { get workshop_guide_path }
    assert_query_budget(0) { get workshop_guide_path(page: "firmware") }
    # The same panels as /admin/stats, uncached here (the test cache is a null store).
    assert_query_budget(14) { load_deferred(stats_path, "Stats/Show", "active", "daily", "funnel", "sources", "writing") }
  end

  test "member pages" do
    sign_in_as users(:member)

    # A team on the project, so the budgets cover loading teammates.
    projects(:station).memberships.create!(user: users(:admin))
    users(:admin).project_invites.create!(project: projects(:unlinked), inviter: users(:member))

    # Nothing deferred (HomeController#index): the whole page in one round trip. Projects bring their members, and
    # the invites waiting for the person come in one more, and the Slack ping box in another.
    assert_query_budget(16) { get home_path }
    # With a ticket claim: the claim, its XP waiting on review and whether a project of theirs was approved.
    Flipper.enable(TicketLine::FLAG)
    TicketClaim.create!(user: users(:member), approved_xp: 750, line: 750)
    assert_query_budget(19) { get home_path }
    Flipper.disable(TicketLine::FLAG)
    assert_query_budget(8) { get projects_path }
    # 11 since journals can have several Lapse timelapses: one preload query, whatever the page holds. The team
    # costs what the owner query it replaced did: members, what each logged here and invites waiting, with journal
    # authors taken from the team. One more for the latest design submission.
    assert_query_budget(12) { get project_path(projects(:station)) }
    assert_query_budget(4) { load_deferred(project_path(projects(:station)), "Projects/Show", "lapse") }
    # Someone else's project: the same, less the design submission, which stays with its team.
    assert_query_budget(9) { get project_path(projects(:admins)) }
    # Journal review on the project page: reviews, to-dos, held XP and whether the team can ask for one.
    assert_query_budget(6) { load_deferred(project_path(projects(:station)), "Projects/Show", "journal_review") }
    assert_query_budget(2) { get new_project_path }
    # Plus the team's members, which the project's serializer carries.
    assert_query_budget(4) { get edit_project_path(projects(:station)) }
    assert_query_budget(2) { get docs_path }
    assert_query_budget(2) { get shop_path }
    assert_query_budget(2) { get visa_path }
    assert_query_budget(2) { get transfers_path }
    # The pet switch: how many journals and the first one's day, in one query.
    assert_query_budget(3) { get settings_path }
    # Not a page: what the pet's timer asks for after every visit and every 30 seconds. The last journal, then
    # huddle sessions, pauses and timer sessions since it, plus the live huddle when one is configured.
    assert_query_budget(4) { get timer_path }
  end

  test "team pages" do
    invite = users(:newcomer).project_invites.create!(project: projects(:station), inviter: users(:member))
    sign_in_as users(:admin)
    assert_query_budget(8) { get join_path(projects(:station).join_token) }

    sign_in_as users(:newcomer)
    assert_query_budget(9) { get invite_path(invite) }
  end

  test "onboarding pages" do
    sign_in_as users(:newcomer)
    # Plus any team invites waiting for them.
    assert_query_budget(8) { get home_path }
  end

  test "banned page" do
    sign_in_as users(:banned)
    assert_query_budget(2) { get sorry_path }
  end

  test "design review pages" do
    submission = submit_design(projects(:station))
    submit_design(projects(:unlinked)).update!(status: "returned")
    reviewer = users(:newcomer)
    reviewer.update!(roles: %w[user design_reviewer])
    sign_in_as reviewer

    assert_query_budget(13) { get review_submissions_path }
    assert_query_budget(14) { load_deferred(review_submissions_path, "Review/Submissions/Index", "submissions", "pagy", "counts") }
    # Searching: the session, the matching page of rows and what they show, then one count for each of the other four tabs.
    assert_query_budget(6) { load_deferred(review_submissions_path(query: "station"), "Review/Submissions/Index", "submissions", "matches") }
    assert_equal 1, response.parsed_body.dig("props", "submissions").size
    # Claims it, then everything the review needs, the same count whatever the number of journals or parts.
    assert_query_budget(30) { get review_submission_path(submission) }
    # A file for the repo viewer: the session, the submission and its snapshot, then finding or making the file.
    # Polling a done one reads its attachment and blob instead of writing.
    assert_query_budget(6) { post review_submission_repo_files_path(submission), params: { path: "board.kicad_pcb" }, as: :json }
    RepoFile.last.store("(kicad_pcb)")
    assert_query_budget(6) { post review_submission_repo_files_path(submission), params: { path: "board.kicad_pcb" }, as: :json }

    # The project page with a submission on it: that, its parts, its payout and its screenshots, the same five queries
    # whatever their number, on top of a fresh sign-in's two.
    sign_in_as users(:member)
    assert_query_budget(19) { get project_path(projects(:station)) }
  end

  test "journal review pages" do
    project = projects(:station)
    project.journals.kept.update_all(duration_minutes: ProgressStatus::FIRST_AT_MINUTES)
    ProgressStatus.refresh(project)
    reviewer = users(:newcomer)
    reviewer.update!(roles: %w[user reviewer])
    sign_in_as reviewer

    assert_query_budget(12) { get journal_review_root_path }
    assert_query_budget(10) { load_deferred(journal_review_root_path, "Review/Progress/Index", "projects", "pagy", "counts") }
    # Claims it, then everything the review needs, the same count whatever the number of journals.
    assert_query_budget(20) { get journal_review_project_path(project) }
    project.progress_status.update!(starred_at: Time.current, starred_by: reviewer)
    assert_query_budget(8) { load_deferred(starred_projects_path, "Review/MarkedProjects/Index", "projects", "pagy") }
    ProgressReview.decide(project.progress_status, reviewer:, verdict: "check_back", feedback: "More photos")
    assert_query_budget(6) { load_deferred(journal_review_projects_path(tab: "decided"), "Review/Progress/Index", "reviews", "pagy") }
  end

  # Past qualifying with design funding, so the balance runs every query it can. Two orders each, and two items with
  # pictures, so the counts are shown not to grow with them. One page per test: a page loaded earlier in the same test
  # leaves the balance's queries cached, which would hide them.
  def setup_shop
    Flipper.enable(ShopController::FLAG)
    submission = submit_design(projects(:station)).tap { it.update!(status: "approved") }
    [ users(:member), users(:admin) ].each do |user|
      user.xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP + 200, day: Date.current)
      GrantPayout.create!(submission:, user:, amount_cents: 500) if user == users(:member)
      [ shop_items(:shirt), shop_items(:sticker) ].each { ShopOrder.place!(user:, item: it, quantity: 1) }
    end
    [ shop_items(:shirt), shop_items(:sticker) ].each { it.image.attach(photo) }
  end

  # The item link is the same page with its popup open, so the same count. The balance (ShopBalance) is four: what they've spent, when they reached qualifying, funding since, approved XP.
  # The first page of the day also records the active day.
  test "shop catalogue" do
    setup_shop
    sign_in_as users(:member)
    assert_query_budget(11) { get shop_path }
  end

  test "shop item" do
    setup_shop
    sign_in_as users(:member)
    assert_query_budget(11) { get shop_item_path(shop_items(:shirt)) }
  end

  test "shop orders" do
    setup_shop
    sign_in_as users(:member)
    assert_query_budget(11) { get shop_orders_path }
  end

  test "admin shop pages" do
    setup_shop
    sign_in_as users(:admin)
    assert_query_budget(11) { get admin_shop_items_path }
    assert_query_budget(8) { get admin_shop_orders_path }
    assert_query_budget(9) { load_deferred(admin_shop_orders_path, "Admin/ShopOrders/Index", "orders", "pagy", "counts", "oldest_pending_at") }
    assert_query_budget(9) { get admin_shop_order_path(ShopOrder.oldest_first.second) }
  end

  test "maker faire pages" do
    # A published entry, so the feed and the editor load photos the way they will for real.
    TicketGrant.create!(user: users(:member), memo: "Qualified")
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("png"), filename: "a.png", content_type: "image/png", metadata: { Journal::UPLOADER_KEY => users(:member).id })
    entry = FaireEntry.start(users(:member))
    entry.update!(title_en: "A", title_zh: "甲", link: "https://github.com/a/a", tagline_en: "A", tagline_zh: "甲", story_en: "A", story_zh: "甲",
      makers: [ { "name" => "Mira", "country" => "SG" } ], photos: [ blob.signed_id ])

    assert_query_budget(4) { get faire_entries_feed_path } # entries, their photos, those photos' files, their videos

    sign_in_as users(:member)
    assert_query_budget(7) { get faire_entries_path } # their entries with each cover
    assert_query_budget(7) { get faire_entry_path(entry.public_id) } # the entry with its photos and its demo video
  end

  test "admin pages" do
    sign_in_as users(:admin)
    # Pages bring their tables and the sidebar's counts with them (PagedTable): a second request for them cost more
    # than the queries. So a `get` here is the whole page, and `load_deferred` is the partial reload that paging, polls
    # and actions make for just those props.

    assert_query_budget(11) { get admin_root_path }
    assert_query_budget(12) { load_deferred(admin_root_path, "Admin/Dashboard/Index", "stats", "activity", "admin_stats") }

    assert_query_budget(3) { get admin_users_path }
    assert_query_budget(8) { load_deferred(admin_users_path, "Admin/Users/Index", "users", "pagy", "total_count") }
    assert_query_budget(12) { get admin_user_path(users(:member)) }
    # The streak calendar, then the latest timezone changes.
    assert_query_budget(9) { load_deferred(admin_user_path(users(:member)), "Admin/Users/Show", "streak", "timezone_changes") }

    assert_query_budget(5) { get admin_projects_path }
    assert_query_budget(8) { load_deferred(admin_projects_path, "Admin/Projects/Index", "projects", "pagy", "total_count") }
    # Plus the team's members.
    assert_query_budget(10) { get admin_project_path(projects(:station)) }
    assert_query_budget(3) { get admin_transfers_path }
    assert_query_budget(8) { load_deferred(admin_transfers_path, "Admin/Transfers/Index", "transfers", "pagy", "counts") }
    # Plus whoever reached out, once anyone has.
    project_transfers(:stardance).update_columns(reached_out_by_id: users(:admin).id, reached_out_at: Time.current)
    assert_query_budget(9) { load_deferred(admin_transfers_path, "Admin/Transfers/Index", "transfers", "pagy", "counts") }
    assert_query_budget(7) { get admin_transfer_path(project_transfers(:stardance)) }
    assert_query_budget(6) { get admin_grants_path }
    # With HCB connected and checked: one person HCB and Fallen disagree about, one grant to an unknown email.
    HcbConnection.create!(connected_by: users(:admin), access_token: "t", token_expires_at: 1.hour.from_now, ledger_checked_at: Time.current)
    HcbOrgGrant.create!(hcb_id: "cdg_a", email: users(:member).email, user: users(:member), amount_cents: 500, status: "active", synced_at: Time.current)
    HcbOrgGrant.create!(hcb_id: "cdg_b", email: "nobody@example.com", amount_cents: 200, status: "active", synced_at: Time.current)
    assert_query_budget(11) { load_deferred(admin_grants_path, "Admin/Grants/Index", "payouts", "pagy", "totals", "ledger") }
    # Review and send's list, with two people waiting.
    [ :station, :unlinked ].each do |key|
      submission = submit_design(projects(key))
      submission.update!(status: "approved", approved_cents: 500)
      GrantPayout.create!(submission:, user: submission.user, amount_cents: 500)
    end
    assert_query_budget(7) { load_deferred(admin_grants_path(tab: "sent"), "Admin/Grants/Index", "ready") }
    assert_query_budget(10) { load_deferred(admin_grants_path(tab: "hcb"), "Admin/Grants/Index", "grants", "pagy", "ledger") }
    assert_query_budget(5) { get admin_sign_offs_path }
    # Two held decisions, so the count is shown not to grow with the rows.
    designer = users(:newcomer).tap { it.update!(roles: %w[user design_reviewer]) }
    [ projects(:station), projects(:unlinked) ].each do |project|
      SubmissionReview.new(submit_design(project), reviewer: designer, verdict: "returned", feedback: "More photos", internal_reason: "Thin",
        rubric: Submission::RUBRIC.keys.index_with { "yes" }).save or flunk("not held")
    end
    assert_query_budget(8) { load_deferred(admin_sign_offs_path, "Admin/SignOffs/Index", "submissions", "pagy") }
    # The desk (vendor/desk): the shell, the queue with its totals, and the case in hand with its journals, parts and team.
    SignOffDesk.available = true
    assert_query_budget(14) { get admin_sign_offs_path }
    assert_query_budget(8) { load_deferred(admin_sign_offs_path, "Admin/SignOffs/Desk", "queue", "pagy", "totals") }
    # The case includes every journal's photos, loaded in one query however many journals there are.
    assert_query_budget(10) { load_deferred(admin_sign_offs_path, "Admin/SignOffs/Desk", "case") }
    SignOffDesk.available = false
    assert_query_budget(4) { get admin_streaks_path }
    assert_query_budget(3) { get admin_flight_checks_path }
    # Everyone near a ticket line with their standing in one query, the page of them, and the tiles in one more.
    assert_query_budget(6) { get admin_tickets_path }
    assert_query_budget(5) { load_deferred(admin_flight_checks_path, "Admin/FlightChecks/Index", "answers", "pagy", "counts") }
    assert_query_budget(3) { get admin_ticket_claims_path }
    assert_query_budget(6) { load_deferred(admin_ticket_claims_path, "Admin/TicketClaims/Index", "claims", "pagy", "counts") }
    assert_query_budget(7) { load_deferred(admin_ticket_claims_path(status: "granted"), "Admin/TicketClaims/Index", "grants", "pagy", "counts") }
    assert_query_budget(2) { get admin_faire_entries_path }
    assert_query_budget(3) { get admin_workshop_rsvps_path }
    assert_query_budget(5) { load_deferred(admin_workshop_rsvps_path, "Admin/WorkshopRsvps/Index", "rsvps", "pagy", "counts") }
    assert_query_budget(9) { load_deferred(admin_streaks_path, "Admin/Streaks/Index", "rows", "pagy", "weeks", "counts") }
    assert_query_budget(8) { load_deferred(admin_streaks_path(tab: "log"), "Admin/Streaks/Index", "rows", "pagy") }

    assert_query_budget(3) { get admin_insights_path }
    # One aggregate per panel, whatever the number of requests recorded.
    assert_query_budget(6) { load_deferred(admin_insights_path, "Admin/Insights/Show", "summary", "series", "breakdown", "slowest", "statuses") }
    assert_query_budget(3) { get admin_stats_path }
    # Recent journals and the huddle, pauses and timer sessions for active builders; the days from signups, visits, journals and the huddle, pauses and timer sessions;
    # the funnel in one; the sources in one; the AI-writing checks in one.
    assert_query_budget(14) { load_deferred(admin_stats_path, "Admin/Stats/Show", "active", "daily", "funnel", "sources", "writing") }
    assert_query_budget(3) { get admin_reviewers_path }
    # Plus the reviewers themselves, once anyone has reviewed.
    assert_query_budget(4) { load_deferred(admin_reviewers_path, "Admin/Reviewers/Show", "reviewers") }
    assert_query_budget(3) { get admin_qualifying_path }
    # Everyone's statuses and the extra tabs' counts in two, the history from everyone's first approval and XP by day,
    # the spread and the hours funnel in one each.
    assert_query_budget(6) { load_deferred(admin_qualifying_path, "Admin/Qualifying/Show", "summary", "history", "spread", "hours_funnel") }
    assert_query_budget(8) { load_deferred(admin_qualifying_path, "Admin/Qualifying/Show", "rows", "pagy") }
    # Who is locking in, the top of them, and their journals.
    assert_query_budget(3) { load_deferred(admin_qualifying_path, "Admin/Qualifying/Show", "locking_in") }
    assert_query_budget(14) { get admin_teams_path }
    # Every week's XP by team, which were paid and the chart's running totals; then the week's teams, chart, leaders
    # (with their hours, pet changes and days with XP) and projects.
    assert_query_budget(13) { load_deferred(admin_teams_path, "Admin/Teams/Show", "history", "overall_timeline", "teams", "timeline", "leaders", "projects") }
    # Every week by the hour, when "All weeks" by weekday is open.
    assert_query_budget(1) { load_deferred(admin_teams_path, "Admin/Teams/Show", "weekdays") }
    assert_query_budget(8) { get admin_jobs_path }
    # A count per status tab, the queue names, then the page of jobs with the execution its status shows.
    assert_query_budget(11) { load_deferred(admin_jobs_path, "Admin/Jobs/Index", "jobs", "pagy", "counts", "queue_names") }
    assert_query_budget(4) { load_deferred(admin_jobs_path(status: "queues"), "Admin/Jobs/Index", "queues") }
    assert_query_budget(3) { get admin_flags_path }

    AdminToken.mint(user: users(:admin), name: "admin@laptop")
    assert_query_budget(8) { get admin_mcp_path }
    assert_query_budget(6) { load_deferred(admin_mcp_path, "Admin/Mcp/Index", "actions", "sql_changes") }
    change = McpSqlChange.request!(sql: "UPDATE projects SET title = 'x' WHERE id = #{projects(:station).id}", admin: users(:admin), token: AdminToken.last)
    assert_query_budget(7) { get admin_sql_change_path(change) }

    # Plus where else its recordings were counted: Fallen journals in one, other transfers in one.
    project_transfers(:stardance).update_column(:lapse_recordings, [ { "key" => "lapse:A", "seconds" => 60 } ])
    assert_query_budget(8) { get admin_transfer_lapse_path(project_transfers(:stardance)) }
  end
end

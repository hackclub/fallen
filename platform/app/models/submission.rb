# A project sent for review, as a design or once it's built, asking for funding for its parts or not. It freezes what
# was sent (the RepoSnapshot, the screenshots, the bill of materials) so the reviewer judges that, whatever happens
# to the repo after. One review decides it (SubmissionReview): approved, returned for changes, or rejected for
# good. A returned project can be submitted again, which makes a new Submission.
# == Schema Information
#
# Table name: submissions
#
#  id                        :bigint           not null, primary key
#  ai_generated              :boolean          default(FALSE), not null
#  ai_usage                  :text
#  approved_cents            :integer
#  bom_csv                   :text
#  bumped_at                 :datetime
#  checks                    :jsonb            not null
#  claim_expires_at          :datetime
#  commit_sha                :string
#  copy_check                :jsonb
#  copy_check_cleared_at     :datetime
#  decided_at                :datetime
#  feedback                  :text
#  flag_reason               :text
#  flagged_at                :datetime
#  internal_deflated_minutes :integer
#  internal_reason           :text
#  journals_until            :datetime
#  kind                      :string           default("design"), not null
#  lock_version              :integer          default(0), not null
#  made_with                 :string           default([]), not null, is an Array
#  note                      :text
#  proposed_at               :datetime
#  proposed_review           :jsonb
#  repo_url                  :string           not null
#  requested_cents           :integer          default(0), not null
#  review_draft              :jsonb
#  review_draft_at           :datetime
#  rubric                    :jsonb            not null
#  sent_back_at              :datetime
#  status                    :string           default("pending"), not null
#  used_ai                   :boolean          default(FALSE), not null
#  ysws_airtable_ids         :jsonb            not null
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#  claimed_by_id             :bigint
#  copy_check_cleared_by_id  :bigint
#  project_id                :bigint           not null
#  proposed_by_id            :bigint
#  repo_snapshot_id          :bigint
#  review_draft_by_id        :bigint
#  reviewer_id               :bigint
#  sent_back_by_id           :bigint
#  sent_back_to_id           :bigint
#  signed_off_by_id          :bigint
#  user_id                   :bigint           not null
#
# Indexes
#
#  index_submissions_on_bumped_at                 (bumped_at)
#  index_submissions_on_claimed_by_id             (claimed_by_id)
#  index_submissions_on_copy_check_cleared_by_id  (copy_check_cleared_by_id)
#  index_submissions_on_project_id                (project_id)
#  index_submissions_on_proposed_at               (proposed_at)
#  index_submissions_on_proposed_by_id            (proposed_by_id)
#  index_submissions_on_repo_snapshot_id          (repo_snapshot_id)
#  index_submissions_on_review_draft_by_id        (review_draft_by_id)
#  index_submissions_on_reviewer_id               (reviewer_id)
#  index_submissions_on_sent_back_by_id           (sent_back_by_id)
#  index_submissions_on_sent_back_to_id           (sent_back_to_id)
#  index_submissions_on_signed_off_by_id          (signed_off_by_id)
#  index_submissions_on_status_and_created_at     (status,created_at)
#  index_submissions_on_user_id                   (user_id)
#  index_submissions_one_pending_per_project      (project_id) UNIQUE WHERE ((status)::text = 'pending'::text)
#
# Foreign Keys
#
#  fk_rails_...  (claimed_by_id => users.id)
#  fk_rails_...  (copy_check_cleared_by_id => users.id)
#  fk_rails_...  (project_id => projects.id)
#  fk_rails_...  (proposed_by_id => users.id)
#  fk_rails_...  (repo_snapshot_id => repo_snapshots.id)
#  fk_rails_...  (review_draft_by_id => users.id)
#  fk_rails_...  (reviewer_id => users.id)
#  fk_rails_...  (sent_back_by_id => users.id)
#  fk_rails_...  (sent_back_to_id => users.id)
#  fk_rails_...  (signed_off_by_id => users.id)
#  fk_rails_...  (user_id => users.id)
#
class Submission < ApplicationRecord
  include PublicIdentifiable

  set_public_id_prefix :sub
  # Replaced by ysws_airtable_ids (one row per person on a team); dropped once this is deployed.
  # already_built is replaced by kind ("build") and the parts list (asks_funding?); both dropped once this is deployed.
  self.ignored_columns += %w[ysws_airtable_id already_built]
  has_paper_trail skip: %i[bom_csv checks copy_check]

  # How far along it is: a design isn't built yet, a build is. Either can ask for funding for parts or not, so a
  # project built with money out of pocket is funded the same way. An approved design can be sent again, as a design or
  # as the build, asking for parts it still needs; once the build is approved, nothing more. Each covers only the
  # journals since the last approval, and the reviewer sees which parts were funded before (ReviewPageProps).
  KINDS = %w[design build].freeze
  STATUSES = %w[pending approved returned rejected withdrawn].freeze
  DECIDED = %w[approved returned rejected].freeze
  MAX_SCREENSHOTS = 5
  MAX_NOTE = 2_000
  # Written questions every reviewer answers the same way, so two reviews of one project can be compared.
  RUBRIC = {
    "complete" => "Is the design finished?",
    "works" => "Would it work as designed?",
    "original" => "Is it their own design, not a copied guide?",
    "documented" => "Could someone else build it from the repo and README?",
    "journals" => "Do the journals show the work it took?"
  }.freeze
  ANSWERS = %w[yes partly no].freeze

  belongs_to :project
  belongs_to :user
  belongs_to :repo_snapshot, optional: true
  belongs_to :reviewer, class_name: "User", optional: true
  belongs_to :claimed_by, class_name: "User", optional: true
  belongs_to :review_draft_by, class_name: "User", optional: true
  # A design reviewer's decision waiting for an admin to sign it off (SubmissionReview#propose).
  belongs_to :proposed_by, class_name: "User", optional: true
  belongs_to :signed_off_by, class_name: "User", optional: true
  # The admin who compared a copy check's match by hand and found it was not a copy (CopyCheck.compared!).
  belongs_to :copy_check_cleared_by, class_name: "User", optional: true
  # A held decision an admin sent back (SubmissionReview.send_back): it stays the proposing reviewer's, first in their
  # queue, until it's proposed or decided again.
  belongs_to :sent_back_by, class_name: "User", optional: true
  belongs_to :sent_back_to, class_name: "User", optional: true
  has_many :bom_items, -> { ordered }, dependent: :delete_all, inverse_of: :submission
  has_many :journal_reviews, dependent: :delete_all
  has_one :grant_payout, dependent: :restrict_with_error
  has_many_attached :screenshots

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :repo_url, presence: true
  validates :note, length: { maximum: MAX_NOTE }
  # What the person says they used AI for, when they tick that they did. Only their team and reviewers see it.
  validates :ai_usage, presence: { message: "needs a few words on what you used AI for" }, if: :used_ai?
  validates :ai_usage, length: { maximum: MAX_NOTE }
  validates :feedback, :internal_reason, length: { maximum: 5_000 }
  validates :internal_deflated_minutes, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :screenshots_are_images, if: -> { attachment_changes.key?("screenshots") }
  # Submitting ends journal review for a project that has had one, and withdrawing brings it back (ProgressStatus).
  after_commit -> { ProgressRefreshJob.perform_later(project_id) }, if: -> { previous_changes.key?("id") || previous_changes.key?("status") }

  # The reviewer a submission was sent back to can still take it: a design reviewer or admin, not banned or deleted, and
  # not on the project's team (User#reviews_designs?, Project.teamed_with).
  SENT_BACK_REVIEWER_CAN_TAKE = <<~SQL.squish.freeze
    SELECT 1 FROM users sent_back_reviewer
    WHERE sent_back_reviewer.id = submissions.sent_back_to_id
      AND sent_back_reviewer.discarded_at IS NULL AND NOT sent_back_reviewer.is_banned
      AND sent_back_reviewer.roles && ARRAY['design_reviewer', 'admin']::varchar[]
      AND NOT EXISTS (SELECT 1 FROM projects WHERE projects.id = submissions.project_id AND projects.user_id = sent_back_reviewer.id)
      AND NOT EXISTS (SELECT 1 FROM project_members WHERE project_members.project_id = submissions.project_id AND project_members.user_id = sent_back_reviewer.id)
  SQL

  scope :pending, -> { where(status: "pending") }
  scope :decided, -> { where(status: DECIDED) }
  scope :approved, -> { where(status: "approved") }
  scope :queued, -> { pending.where(flagged_at: nil, proposed_at: nil) }
  scope :awaiting_sign_off, -> { pending.where.not(proposed_at: nil) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :matching, ->(query) { SubmissionSearch.apply(self, query) }
  # The queue as one reviewer sees it: what was sent back to them first, then ones from someone who told the flight check
  # their travel is booked (FlightCheck::BOOKED_SQL), then bumped ones, then the one waiting longest. What was sent back to someone else stays theirs and isn't in it, unless they can no longer review
  # it (SENT_BACK_REVIEWER_CAN_TAKE), so it never sits out of everyone's reach.
  scope :queue_for, ->(reviewer) {
    queued.where("submissions.sent_back_to_id IS NULL OR submissions.sent_back_to_id = ? OR NOT EXISTS (#{SENT_BACK_REVIEWER_CAN_TAKE})", reviewer.id)
      .in_queue_order_for(reviewer)
  }
  scope :in_queue_order_for, ->(reviewer) {
    order(Arel.sql(sanitize_sql_array([ "submissions.sent_back_to_id = ? DESC NULLS LAST", reviewer.id ])))
      .order(Arel.sql("#{FlightCheck::BOOKED_SQL} DESC")).order(Arel.sql("submissions.bumped_at IS NULL")).order(:created_at, :id)
  }

  STATUSES.each { |status| define_method(:"#{status}?") { self.status == status } }
  def decided? = status.in?(DECIDED)
  def awaiting_sign_off? = pending? && proposed_at.present?
  def sent_back? = pending? && sent_back_at.present?
  # A copy check match nobody has compared yet: approving waits for an admin to look (CopyCheck).
  def copy_check_holds_approval? = copy_check&.dig("status") == "match" && copy_check_cleared_at.nil?
  def requested_text = Money.format(requested_cents)
  def asks_funding? = requested_cents.positive?
  def includes_part?(kind) = made_with.include?(kind)
  # Its team asked for it to be looked at soon (FlightCheck): first in the review queue after what was sent back.
  def bump! = bumped_at? || update!(bumped_at: Time.current)

  # Sends the project in, or returns an unsaved Submission whose errors say why not. `items` are BomItem attribute
  # hashes, `screenshots` signed blob ids. `built` says it's built, and only a
  # project asking for `funding` has a parts list. `without` is the parts the person ticked their project doesn't have
  # (SubmissionChecks::WAIVABLE).
  def self.submit(project:, user:, snapshot:, note:, items:, screenshots:, without: [], bom_csv: nil, used_ai: false, ai_usage: nil, built: false, funding: false)
    used_ai = ActiveModel::Type::Boolean.new.cast(used_ai) || false
    built = ActiveModel::Type::Boolean.new.cast(built) || false
    funding = ActiveModel::Type::Boolean.new.cast(funding) || false
    items = [] unless funding
    submission = new(project:, user:, repo_snapshot: snapshot, repo_url: snapshot&.url.to_s, commit_sha: snapshot&.commit_sha,
      note: note.to_s.strip.presence,
      used_ai:, ai_usage: (ai_usage.to_s.strip.presence if used_ai), kind: built ? "build" : "design",
      bom_csv: (bom_csv.to_s.byteslice(0, BomImport::MAX_BYTES).presence if funding))
    Array(items).first(BomItem::MAX_ITEMS).each_with_index do |attrs, i|
      submission.bom_items.build(attrs.to_h.symbolize_keys.slice(*BomItem::FIELDS).merge(position: i))
    end
    submission.screenshots.attach(Array(screenshots).first(MAX_SCREENSHOTS).compact_blank)
    submission.requested_cents = submission.bom_items.sum(&:requested_cents)
    checker = SubmissionChecks.new(project:, snapshot:, without:, screenshots: submission.screenshots.attachments.size, items: submission.bom_items, funding:,
      funded_before: funded?(project), journals_since: last_approved_cutoff(project))
    submission.checks = checker.run
    submission.made_with = checker.made_with

    submission.refuse_unless_ready
    submission.save if submission.errors.empty?
    submission
  rescue ActiveRecord::RecordNotUnique
    submission.errors.add(:base, "This project is already waiting for review")
    submission
  end

  # Reads the repository checks again from the snapshot it was sent with, keeping the rest as they were sent. For
  # submissions sent while those checks weren't running. Nobody could tick what their project lacks then, so only
  # what the repo shows it has is needed, and nothing says they ticked anything.
  def recheck_repo!
    return unless repo_snapshot&.done?

    checker = SubmissionChecks.new(project:, snapshot: repo_snapshot, without: SubmissionChecks::WAIVABLE, screenshots: 0, items: [], stale_ok: true)
    repo = checker.run_repo.reject { |c| c["key"].in?(%w[no_pcb no_cad]) }
    update_columns(checks: repo + checks.reject { |c| c["key"].in?(SubmissionChecks::REPO_KEYS) }, made_with: checker.made_with)
  end

  # The most an unfinished review can take, written out as JSON.
  MAX_DRAFT_BYTES = 200.kilobytes
  DRAFT_KEYS = %w[rubric journals feedback internal ai cut].freeze

  # Saves an unfinished review (SubmissionReview's fields as the review page holds them) for whoever holds the
  # submission, so leaving the page loses nothing and the next reviewer starts from it. False when they don't hold it
  # (someone else does, or it's decided), so a tab left open can't write over another reviewer's work.
  def save_review_draft(reviewer, data)
    data = self.class.review_draft_data(data)
    return false unless data

    Submission.pending.where(id:, claimed_by_id: reviewer.id).where(claim_expires_at: Time.current..)
      .update_all(review_draft: data, review_draft_at: Time.current, review_draft_by_id: reviewer.id, updated_at: Time.current) == 1
  end

  # An unfinished review's fields, or nil when it's too big to keep.
  def self.review_draft_data(data)
    data = data.to_h.stringify_keys.slice(*DRAFT_KEYS)
    data unless data.to_json.bytesize > MAX_DRAFT_BYTES
  end

  # The last moment a journal can have been logged and still count toward this design: when it was submitted, or
  # earlier when staff set journals_until to leave out build journals logged while it waited.
  def journals_cutoff = journals_until || created_at

  # Where this submission's journals start: after the cutoff of the project's last approved submission before it, so
  # a build doesn't count the design's hours again (SubmissionReview.journals_for). Nil for the first one.
  def journals_since = self.class.last_approved_cutoff(project, before: created_at)

  def self.last_approved_cutoff(project, before: nil)
    scope = approved.where(project:)
    scope = scope.where(created_at: ...before) if before
    scope.maximum(Arel.sql("COALESCE(journals_until, created_at)"))
  end

  def build? = kind == "build"

  # Whether an approval has funded any of the project's parts already.
  def self.funded?(project) = approved.where(project:).where(approved_cents: 1..).exists?

  # The project's hours as staff count them, for YSWS: the time that counts less the reviewer's internal cut
  # (internal_deflated_minutes). The person never sees the cut, and their journals, XP and funding don't move with it.
  def internal_minutes
    counted = SubmissionReview.journals_for(self).sum("COALESCE(reviewed_minutes, duration_minutes)")
    [ counted - internal_deflated_minutes.to_i, 0 ].max
  end

  # The same hours split by whose journals they are, for a team's one YSWS row per person. The internal cut is shared
  # in proportion to each person's time, a leftover minute going to whoever's share lost the most to rounding.
  def internal_minutes_by_user
    counted = SubmissionReview.journals_for(self).group(:user_id).sum("COALESCE(reviewed_minutes, duration_minutes)").select { |_, minutes| minutes.positive? }
    total = counted.values.sum
    cut = [ internal_deflated_minutes.to_i, total ].min
    return counted if cut.zero?

    shares = counted.transform_values { it * cut / total }
    counted.sort_by { |id, minutes| [ -(minutes * cut % total), id ] }.first(cut - shares.values.sum).each { |id, _| shares[id] += 1 }
    counted.to_h { |id, minutes| [ id, minutes - shares[id] ] }
  end

  # Taken back by the person while it waits, so they can fix something. Nothing about it is kept for review.
  def withdraw!
    with_lock do
      raise ActiveRecord::RecordInvalid, self unless pending?

      update!(status: "withdrawn", claimed_by: nil, claim_expires_at: nil)
    end
  end

  # The latest submission of each kind for a project page: what it shows as the project's status.
  def self.latest_for(project) = project.submissions.where.not(status: "withdrawn").newest_first.first

  def refuse_unless_ready
    errors.add(:base, "Only people on the team can submit this project") unless project.on_team?(user)
    errors.add(:base, "This project is already waiting for review") if Submission.pending.exists?(project:)
    errors.add(:base, "This build was already approved") if Submission.approved.exists?(project:, kind: "build")
    errors.add(:base, "This project was rejected, so it can't be submitted again") if Submission.where(project:, status: "rejected").exists?
    errors.add(:repo_url, "needs checking again: it was checked over #{RepoSnapshot::FRESH_FOR.inspect} ago") unless repo_snapshot&.project_id == project.id && repo_snapshot.fresh?
    errors.add(:note, "should say what you changed since the last review") if note.blank? && returned_since_approval?
    bom_items.each_with_index do |item, i|
      item.errors.full_messages.each { |message| errors.add(:bom_items, "row #{i + 1}: #{message}") } unless item.valid?
    end
    failed = checks.select { |check| check["status"] == "fail" }
    errors.add(:checks, failed.map { |check| check["detail"].delete("[]") }.join(" ")) if failed.any?
  end

  private

  def returned_since_approval?
    since = self.class.last_approved_cutoff(project)
    returns = Submission.where(project:, status: "returned")
    (since ? returns.where(created_at: since..) : returns).exists?
  end

  def screenshots_are_images
    screenshots.attachments.select(&:new_record?).each do |attachment|
      blob = attachment.blob
      next errors.add(:screenshots, "must be PNG, JPEG, GIF or WebP images") unless blob.content_type.in?(Journal::IMAGE_TYPES)
      next errors.add(:screenshots, "must be under #{Journal::MAX_IMAGE_BYTES / 1.megabyte} MB") if blob.byte_size > Journal::MAX_IMAGE_BYTES

      uploader = blob.metadata[Journal::UPLOADER_KEY]
      teammates = project.teammates.map(&:id)
      # A resubmission may keep the screenshots of the one before it.
      earlier = ActiveStorage::Attachment.where(blob_id: blob.id, record_type: "Submission", record_id: Submission.where(project_id:).select(:id))
      elsewhere = ActiveStorage::Attachment.where(blob_id: blob.id).where.not(id: earlier.select(:id)).exists?
      errors.add(:screenshots, "must be images uploaded for this project") if elsewhere || (uploader && !uploader.in?(teammates))
    end
  end
end

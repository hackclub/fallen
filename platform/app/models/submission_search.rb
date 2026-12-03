# The design review page's search box (Review::SubmissionsController#index). One box takes whatever a reviewer has to
# hand: the project's title, a maker's name or email (the submitter, the owner or a team member), the GitHub repo, or a
# Fallen link (a project, submission or person page, or just its prj_/sub_/usr_ id).
class SubmissionSearch
  MAX_LENGTH = 200
  PUBLIC_ID = /\b(?:prj|sub|usr)_[A-Za-z0-9]+\b/i
  GITHUB_REPO = %r{github\.com[/:]([\w.-]+)/([\w.-]+?)(?:\.git)?(?:[/?#]|\z)}i

  # What a search box can send: Postgres refuses a null byte, and nobody searches with a page of text.
  def self.clean(query) = query.to_s.delete("\u0000").strip.first(MAX_LENGTH)

  def self.apply(scope, query) = new(query).apply(scope)

  def initialize(query)
    @query = self.class.clean(query)
  end

  # Text and ids are both tried: a repo or title can contain something shaped like an id (prj_board), and a pasted
  # Fallen link matches no title or repo, so it only finds the records it names.
  def apply(scope)
    return scope if @query.blank?

    scope = scope.joins(:project)
    ids = @query.scan(PUBLIC_ID)
    found = by_text(scope)
    ids.any? ? found.or(by_public_ids(scope, ids)) : found
  end

  private

  def by_public_ids(scope, ids)
    scope.where(project_id: Project.where_public_ids(ids).select(:id))
      .or(scope.where(id: Submission.where_public_ids(ids).select(:id)))
      .or(made_by(scope, User.where_public_ids(ids).select(:id)))
  end

  def by_text(scope)
    q = "%#{Submission.sanitize_sql_like(@query)}%"
    scope.where("projects.title ILIKE ?", q)
      .or(scope.where("submissions.repo_url ILIKE ANY (ARRAY[:repo]) OR projects.repo_url ILIKE ANY (ARRAY[:repo])", repo: repo_patterns(q)))
      .or(made_by(scope, User.where("users.display_name ILIKE :q OR users.email ILIKE :q", q:).select(:id)))
  end

  # The people behind a submission: who sent it, who owns the project and everyone on its team. The people are found
  # once and the submissions matched against them, not the users table scanned again for every submission.
  def made_by(scope, users)
    scope.where(user_id: users)
      .or(scope.where(projects: { user_id: users }))
      .or(scope.where(project_id: ProjectMember.where(user_id: users).select(:project_id)))
  end

  # A pasted GitHub link matches that repo whatever its form (https or ssh, .git, a deeper page), and not a longer
  # name that starts the same (owner/board doesn't find owner/board-v2).
  def repo_patterns(q)
    match = @query.match(GITHUB_REPO)
    return [ q ] unless match

    repo = Submission.sanitize_sql_like("github.com/#{match[1]}/#{match[2]}")
    [ "%#{repo}", "%#{repo}/%", "%#{repo}.git", "%#{repo}?%", "%#{repo}#%" ]
  end
end

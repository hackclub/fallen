# The checks a design submission must pass before it goes in the queue, run the same way in the submit popup and
# again when it is sent (Submission.submit), so the popup can't be skipped. A failed check blocks; a warning is
# shown to the person and to the reviewer. Built from what we already have (the RepoSnapshot, the journals), so it
# never touches the network.
#
# Nobody is asked what their project has. A PCB file or gerbers in the repo means it has a PCB, a CAD source, STL or
# Onshape link means it has 3D-modeled parts, and either one needs its source files. A STEP only counts as modeled
# parts when there's no PCB, since EDA tools export one of the board. When the repo shows
# neither, both are needed unless the person ticks that their project doesn't have one (`without`), which the
# reviewer sees.
class SubmissionChecks
  WAIVABLE = %w[pcb cad].freeze
  # Checks read from the repository, which a re-check (Submission#recheck_repo!) replaces.
  REPO_KEYS = %w[repo readme readme_images pcb_source gerbers step cad_source firmware repo_bom design_files no_pcb no_cad].freeze
  PCB_SOURCE = /\.(?:kicad_pcb|kicad_sch|kicad_pro|brd|sch|pcbdoc|schdoc|prjpcb|epro2?|eprj2?|epru|fzz|lch|dip)\z/i
  GERBERS = /gerber|\.(?:gbr|gtl|gbl|gto|gbo|gts|gbs|gko|gm1|drl|xln)\z/i
  STEP = /\.(?:step|stp)\z/i
  CAD_SOURCE = /\.(?:f3d|f3z|fcstd|scad|blend|sldprt|sldasm|ipt|iam|skp|3dm|shapr|onshape)\z/i
  MESH = /\.(?:stl|3mf)\z/i
  ONSHAPE = /cad\.onshape\.com/i
  # Parts the funding docs ask people to design rather than buy (docs/project-funding.mdx).
  READY_MADE = /\b(?:dev\s*(?:board|kit)|development\s*board|arduino|esp32[-\s]?(?:devkit|wroom[-\s]?devkit|c3[-\s]?super\s*mini)|nodemcu|wemos|d1\s*mini|raspberry\s*pi\s*pico|pico\s*w?\b|feather|xiao|breakout|module)\b/i
  IMAGE = /!\[[^\]]*\]\([^)]+\)|<img\b/i
  SELF_CLAIMED_SHARE = 0.5

  # A detail with a doc names a page under /docs; the [bracketed] words in it link there. A failure with `waive` goes
  # away when the person ticks that their project has no such part.
  Check = Data.define(:key, :label, :status, :detail, :doc, :waive)

  def self.blocking?(checks) = checks.any? { |check| check["status"] == "fail" }

  # `journals_since` is where a build's journals start (Submission.last_approved_cutoff): only those count here. Only a
  # project asking for `funding` has its parts list checked. One `funded_before` lists only the parts it still needs,
  # so it isn't held to the repo's whole bom.csv.
  def initialize(project:, snapshot:, screenshots:, items:, without: [], funding: true, funded_before: false, stale_ok: false, journals_since: nil)
    @funding = funding
    @funded_before = funded_before
    @journals_since = journals_since
    @project = project
    @snapshot = snapshot
    @without = Array(without).map(&:to_s) & WAIVABLE
    @screenshots = screenshots
    @items = items
    @stale_ok = stale_ok
  end

  def run = as_json([ *repo_checks, screenshot_check, *(bom_checks if @funding), *journal_checks ])
  def run_repo = as_json(repo_checks)

  # What the project has, from its repo and what the person ticked (Submission#made_with).
  def made_with
    return [] unless @snapshot&.done?

    @made_with ||= WAIVABLE.select { |kind| detected?(kind) || !@without.include?(kind) }
  end

  private

  def as_json(checks) = checks.compact.map { |check| check.to_h.compact.transform_keys(&:to_s) }

  def check(key, label, ok, detail, level: "fail", doc: nil, waive: nil)
    Check.new(key:, label:, status: ok ? "pass" : level, detail: ok ? nil : detail, doc: ok ? nil : doc, waive: ok ? nil : waive)
  end

  def detected?(kind)
    paths = (@paths ||= @snapshot.paths)
    case kind
    when "pcb" then paths.any? { |p| p.match?(PCB_SOURCE) || p.match?(GERBERS) }
    when "cad" then onshape? || paths.any? { |p| p.match?(CAD_SOURCE) || p.match?(MESH) || (p.match?(STEP) && !detected?("pcb")) }
    end
  end

  def onshape? = @snapshot.readme.to_s.match?(ONSHAPE)

  # Ticked as missing while the repo shows none: fine, but the reviewer should know.
  def waived_checks
    if WAIVABLE.none? { |kind| made_with.include?(kind) }
      return [ check("design_files", "Has design files", false, "We couldn't find a PCB or any 3D-modeled parts in your repo. Fallen projects are hardware you designed, so add your design files.") ]
    end

    [ (check("no_pcb", "No PCB", false, "You said your project doesn't have a PCB.", level: "warn") unless made_with.include?("pcb")),
      (check("no_cad", "No 3D-modeled parts", false, "You said your project doesn't have any 3D-modeled parts.", level: "warn") unless made_with.include?("cad")) ]
  end

  def repo_checks
    unless @snapshot&.done?
      return [ check("repo", "Repository is public", false, @snapshot&.error || "Check your repository first") ]
    end
    return [ check("repo", "Repository is up to date", false, "It was read over #{RepoSnapshot::FRESH_FOR.inspect} ago. Check it again.") ] unless @stale_ok || @snapshot.fresh?

    paths = @snapshot.paths
    [
      check("repo", "Repository is public", true, nil),
      check("readme", "Has a README", @snapshot.readme_path.present?, "Add a README.md that says what your project is, why you made it and how to use it."),
      (check("readme_images", "README has pictures", @snapshot.readme.to_s.match?(IMAGE), "Show your 3D model, PCB and schematic in the README.", level: "warn") if @snapshot.readme_path),
      *(made_with.include?("pcb") ? pcb_checks(paths) : []),
      *(made_with.include?("cad") ? cad_checks(paths) : []),
      *waived_checks,
      (check("repo_bom", "bom.csv is in the repo", @snapshot.bom_path.present? && @snapshot.bom_csv.present?,
        @snapshot.bom_path.present? ? "#{@snapshot.bom_path} in your repo is empty. Commit the parts list there too." : "Commit your bom.csv too, so the repo has everything.",
        level: "warn") if @funding)
    ]
  end

  def pcb_checks(paths)
    [ check("pcb_source", "PCB source files", paths.any? { |p| p.match?(PCB_SOURCE) }, "Add your PCB project (for KiCad: .kicad_pro, .kicad_sch and .kicad_pcb; for EasyEDA Pro: the .epro2 file).",
        waive: ("pcb" unless detected?("pcb"))),
      check("gerbers", "Gerbers", paths.any? { |p| p.match?(GERBERS) }, "Add your gerbers (a gerbers.zip is fine) so it can be made.", level: "warn") ]
  end

  def cad_checks(paths)
    waive = "cad" unless detected?("cad")
    [ check("step", "STEP files", paths.any? { |p| p.match?(STEP) }, "Export a .step of each part you modeled.", waive:),
      check("cad_source", "CAD source", onshape? || paths.any? { |p| p.match?(CAD_SOURCE) }, "Add your CAD source files (.f3d, .FCStd...) or an Onshape link in the README.", waive:) ]
  end

  def screenshot_check = check("screenshot", "Screenshot", @screenshots.positive?, "Add a screenshot that shows off your design.")

  def bom_checks
    parts = @items.select { |item| item.kind == "part" && !item.owned }
    missing = parts.reject { |item| item.link.present? && item.total_cents.to_i.positive? }
    ready_made = parts.select { |item| item.name.to_s.match?(READY_MADE) }
    [
      check("bom", "Bill of materials", @items.any? && @items.sum { |item| item.owned ? 0 : item.total_cents.to_i }.positive?, "Add the parts you need, with prices."),
      check("bom_lines", "Every part has a link and price", missing.empty?, "#{missing.first(3).map(&:name).to_sentence}#{" and more" if missing.size > 3} #{missing.one? ? "needs" : "need"} a link and a price."),
      check("bom_ready_made", "No ready-made boards", ready_made.size <= 1, "#{ready_made.first(3).map(&:name).to_sentence} look ready-made. Funding is for parts of your own design.", level: "warn"),
      repo_bom_check
    ].compact
  end

  # The repo's bom.csv and the one in the popup should be the same list.
  def repo_bom_check
    return if @funded_before || @snapshot&.bom_csv.blank? || @items.none?

    rows = @snapshot.bom_state == "done" ? @snapshot.bom_items : BomImport.parse(@snapshot.bom_csv).items
    theirs = rows.reject(&:owned).sum { |item| item.total_cents.to_i }
    ours = @items.reject(&:owned).sum { |item| item.total_cents.to_i }
    check("bom_matches_repo", "Matches the repo's bom.csv", (theirs - ours).abs <= [ ours / 20, 100 ].max,
      "The repo's bom.csv adds up to #{Money.format(theirs)} but this one is #{Money.format(ours)}. Update the one in your repo.", level: "warn")
  end

  def journal_checks
    journals = @project.journals.kept.written_here
    journals = journals.where("journals.created_at > ?", @journals_since) if @journals_since
    logged = journals.where.not(duration_minutes: nil)
    minutes = logged.sum(:duration_minutes)
    claimed = logged.where(hours_self_claimed: true).sum(:duration_minutes)
    short = logged.pluck(:body, :duration_minutes).count { |body, m| Journal.written_length(body) < Journal.body_length_needed(m) }
    flagged = WritingCheck.where(journal_id: journals.select(:id)).flagged.exists?
    [
      @journals_since ? check("journals", "Has journals", minutes.positive?, "Log journals of your build first.") :
        check("journals", "Has journals", minutes.positive?, "Log journals first. You must have a finished design by this point! Learn more [here]!", doc: "start-here"),
      check("journal_hours", "Every journal has hours", !journals.needing_hours.exists?, "Some journals still need their hours."),
      check("self_claimed", "Hours are backed by tracked time", minutes.zero? || claimed < minutes * SELF_CLAIMED_SHARE, "Most of the hours weren't tracked (huddle or Lapse). Reviewers will look closely at those journals, so make sure they're detailed. If you're unsure, check [this] out.", level: "warn", doc: "journaling"),
      check("journal_length", "Journals explain the work", short.zero?, "#{short} #{short == 1 ? "journal is" : "journals are"} short for the time logged.", level: "warn"),
      check("writing", "Journals are in your own words", !flagged, "A journal was flagged as likely AI-written.", level: "warn")
    ]
  end
end

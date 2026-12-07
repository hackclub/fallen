# Sending a project for review from the submit popup, and unsubmitting it while it waits.
class SubmissionsController < ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Re-added below: Rails raises on the `except: :index` default without an index action
  after_action :verify_authorized
  rate_limit to: 5, within: 1.minute, only: :create, by: -> { current_user.id }

  FLAG = :design_submissions

  def create
    project = Project.kept.find_by_public_id!(params[:project_id])
    authorize Submission.new(project:)
    raise Pundit::NotAuthorizedError unless Flipper.enabled?(FLAG, current_user)
    if (waiting = project.unverified_teammates).any?
      waiting.each { RefreshVerificationJob.ask_for(it) } # What we have may be from before they verified
      return redirect_to project_path(project), alert: unverified_alert(waiting)
    end
    return redirect_to project_path(project), alert: "Share your address with Hack Club Auth first." if current_user.needs_hca_address?

    fields = params.expect(submission: [ :snapshot_id, :note, :bom_csv, :used_ai, :ai_usage, :built, :funding, without: [], screenshots: [], items: [ BomItem::FIELDS ] ])
    submission = Submission.submit(project:, user: current_user, snapshot: project.repo_snapshots.find_by_public_id(fields[:snapshot_id]),
      without: fields[:without], note: fields[:note], items: fields[:items]&.map(&:to_h), screenshots: fields[:screenshots], bom_csv: fields[:bom_csv],
      used_ai: fields[:used_ai], ai_usage: fields[:ai_usage], built: fields[:built], funding: fields[:funding])

    if submission.persisted?
      redirect_to project_path(project), notice: "Submitted! A reviewer will look at it soon."
    else
      inertia_errors(submission, fallback_location: project_path(project))
    end
  end

  def destroy
    submission = Submission.find_by_public_id!(params[:id])
    authorize submission
    submission.withdraw!
    redirect_to project_path(submission.project), notice: "Unsubmitted. Submit it again when it's ready."
  end

  private

  def unverified_alert(waiting)
    if waiting.include?(current_user)
      current_user.verification_pending? ? "Hack Club Auth is still checking your ID." : "Verify your identity with Hack Club Auth first."
    else
      "#{waiting.map(&:display_name).to_sentence} still #{waiting.one? ? "needs" : "need"} to verify with Hack Club Auth."
    end
  end
end

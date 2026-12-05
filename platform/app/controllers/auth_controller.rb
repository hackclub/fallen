class AuthController < ApplicationController
  include OauthState
  include TrialCookie

  allow_unauthenticated_access only: %i[new create] # The OAuth flow runs before there is a session
  allow_trial_access only: %i[new create destroy] # Signing in with HCA is how a trial account becomes a real one
  skip_before_action :redirect_banned_user!, only: :destroy # Banned users must still be able to sign out
  skip_before_action :remember_signup_source, only: :create # The referrer here is HCA, not where the person came from
  skip_before_action :ask_for_owed_hca_address!, only: %i[new create destroy] # These are the asking, or leaving
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Acts only on the current session
  rate_limit to: 60, within: 3.minutes, only: :create, with: -> { redirect_to root_path, alert: "Too many attempts, try again in a few minutes." }

  def new
    return redirect_to dev_path if !HCA.configured? && Rails.env.local?
    return redirect_to root_path, alert: "Hack Club Auth is not configured (HCA_CLIENT_ID / HCA_CLIENT_SECRET)." unless HCA.configured?

    # `address` comes from the submit popup (User#needs_hca_address?), which also says where to come back to.
    remember_return_to(params[:return_to]) if params[:return_to].present?
    session[:asked_for_address] = session[:hca_address_checked] = true if params[:address].present?
    url = HCA.authorize_url(hca_callback_url, issue_oauth_state, login_hint: params[:login_hint], address: params[:address].present?)
    redirect_to url, allow_other_host: true
  end

  def create
    unless consume_oauth_state(params[:state])
      Rails.logger.warn({ event: "auth.state_mismatch" }.to_json)
      return redirect_to root_path, alert: "Sign in failed (state mismatch). Please try again."
    end

    # Turning down the address ask leaves someone already signed in where they were.
    return redirect_to after_sign_in_path if params[:error].present? && user_signed_in? && !current_user.trial?
    return redirect_to root_path, alert: "Sign in was cancelled." if params[:error].present?

    user = redeem_hca_code(params[:code], params[:state])
    forget_trial
    asked = session.delete(:asked_for_address) # Before sign_in resets the session
    sign_in(user)
    session[:hca_address_checked] = true # Asked just below, or already asked on the way here
    Rails.logger.info({ event: "auth.signed_in", user_id: user.id }.to_json)
    resend_ysws_rows(user) if user.saved_change_to_hca_scopes? && user.hca_address_shared? && !user.hca_address_missing
    # Once per sign-in, so someone who doesn't share it still gets in.
    return redirect_to sign_in_path(address: 1, return_to: after_sign_in_path) if user.owes_hca_address? && !asked
    return redirect_to HCA.address_portal_url(return_to: URI.join(request.base_url, after_sign_in_path).to_s), allow_other_host: true if user.hca_address_missing

    redirect_to after_sign_in_path, notice: "Welcome back, #{user.display_name}!"
  rescue HCA::Error, Faraday::Error, ActiveRecord::RecordInvalid => e
    Sentry.capture_exception(e)
    Rails.logger.error({ event: "auth.failed", error: e.message }.to_json)
    redirect_to root_path, alert: "Sign in failed: #{e.message}"
  end

  def destroy
    sign_out
    redirect_to root_path, notice: "Signed out. See you soon!"
  end

  private

  # Rows sent before the address was shared go without it; sending them again fills it in.
  def resend_ysws_rows(user)
    Submission.approved.where(project_id: user.journals.select(:project_id)).find_each do |submission|
      YswsSubmissionJob.perform_later(submission) if submission.ysws_airtable_ids.key?(user.id.to_s)
    end
  end

  # Mobile Safari sometimes loads the callback twice at once, and HCA redeems a code only once. The browser keeps
  # whichever response comes last, so the second request waits for the first and signs in the same person. Keyed on
  # the state too, which only that browser's cookie holds, so a code seen elsewhere can't sign anyone in.
  def redeem_hca_code(code, state)
    key = "hca_code:#{Digest::SHA256.hexdigest("#{code}:#{state}")}"
    return wait_for_first_callback(key) unless Rails.cache.write(key, :pending, unless_exist: true, expires_in: 1.minute)

    begin
      user = User.from_hca_code!(code, hca_callback_url, signup_source: take_signup_source, trial: (current_user if current_user&.trial?))
    rescue StandardError
      Rails.cache.delete(key)
      raise
    end
    Rails.cache.write(key, user.id, expires_in: 1.minute)
    user
  end

  # Up to 30s: the first request makes two HCA calls, each allowed 5s to connect and 10s to answer.
  def wait_for_first_callback(key)
    300.times do
      id = Rails.cache.read(key)
      return User.find(id) if id.is_a?(Integer)
      break if id.nil?

      sleep 0.1
    end
    raise HCA::Error, "this sign-in link was already used. Please try again."
  end
end

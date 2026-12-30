# frozen_string_literal: true

module JobCompletionPrompt
  private

  def offer_completed_jobs(record)
    return unless record.persisted? && record.errors.empty?

    jobs = JobsCompletedBy.call(record, current_member)
    return if jobs.empty?

    @job_completion_prompt = render_to_string(partial: 'jobs/completion_prompt', locals: { jobs: }, formats: [:html])
    flash[:completed_job_ids] = jobs.map(&:id) unless request.format.json?
  end
end

# frozen_string_literal: true

# The jobs on a seed's packet, offered to the grower for a planting they sowed from it. Each is due when the packet says.
# If it doesn't say, the day is borrowed from the same job in the crop's job template, which is only an estimate, or else
# there is none. The packet's job takes the place of the template's, so that the grower isn't offered both.
class PacketJobs
  Offer = Struct.new(:job, :due_date, :estimated, :step, keyword_init: true) do
    delegate :name, :words, to: :job
    alias_method :estimated?, :estimated
  end

  # They are asked once for a planting.
  ANSWERED_FOR = 10.years

  delegate :any?, :size, to: :offers

  def initialize(planting, today: Time.zone.today)
    @planting = planting
    @today = today
  end

  # What they have yet to answer. A job whose day has gone by is left out, as it is from the crop's templates.
  def offers
    @offers ||= open? ? packet_jobs.filter_map { |job| offer(job) } : []
  end

  # Makes jobs of those chosen by name, and doesn't ask about the rest again. The jobs made.
  def add(names)
    jobs = offers.select { |offer| names.include?(offer.name) }.map { |offer| create_job(offer) }
    dismiss
    jobs
  end

  def dismiss
    JobIdeaDismissal.hide!(@planting.owner, key, ANSWERED_FOR)
    JobIdeas.forget_count(@planting.owner)
    @offers = []
  end

  private

  def key
    "packet:#{@planting.id}"
  end

  # Part of a sowing that was moved elsewhere was already asked about, when it was sown.
  def open?
    @planting.active && @planting.planted_at.present? && @planting.source_planting_id.nil? && own_seed? &&
      !JobIdeaDismissal.hiding.exists?(member: @planting.owner, key:)
  end

  # What was read on a packet is only for the seed's owner to see.
  def own_seed?
    @planting.parent_seed.present? && @planting.parent_seed.owner_id == @planting.owner_id
  end

  def packet_jobs
    SeedSuggestions.new(@planting.parent_seed).jobs
  end

  # Nothing, if the planting has the job already or it is too late for it.
  def offer(job)
    entry = entries.find { |candidate| job.same_as?(candidate.step) }
    entries.delete(entry)
    return if entry && added_step_ids.include?(entry.step.id)

    printed = sown_on + job.days_after_sowing if job.days_after_sowing
    due_date = printed || borrowed_date(entry)
    Offer.new(job:, due_date:, estimated: printed.nil? && due_date.present?, step: entry&.step) unless due_date&.<(@today)
  end

  # A template counts from planting out as if that were the day of sowing, which it isn't for a seed.
  def borrowed_date(entry)
    entry.date if entry&.date && !entry.step.anchor_planting_out? && entry.date > sown_on
  end

  def sown_on
    @planting.planted_at.to_date
  end

  # The steps of the crop's templates that no job has been matched with, and their days.
  def entries
    @entries ||= @planting.crop.published_job_templates.includes(:steps).order(:name).flat_map do |template|
      CropJobSchedule.new(template, planting_out_on: sown_on, first_harvest_on: @planting.first_harvest_predicted_at&.to_date,
                                    today: @today).entries
    end
  end

  def added_step_ids
    @added_step_ids ||= @planting.jobs.where.not(crop_job_step_id: nil).pluck(:crop_job_step_id)
  end

  def create_job(offer)
    Job.create!(name: offer.name, description: offer.words.presence, due_date: offer.due_date, owner: @planting.owner,
                jobbable: @planting, crop_job_step: offer.step)
  end
end

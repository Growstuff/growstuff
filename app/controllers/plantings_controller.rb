# frozen_string_literal: true

class PlantingsController < DataController
  after_action :update_crop_medians, only: %i(create update destroy)
  after_action :update_planting_medians, only: :update
  respond_to :ics, only: [:index] # TODO: This can be shifted up when all relevant controllers respond to ical

  def index
    @show_all = params[:all] == '1'

    @owner = Member.find_by!(slug: params[:member_slug]) if params[:member_slug].present?
    @crop = Crop.find_by(slug: params[:crop_slug]) if params[:crop_slug]

    @plantings = plantings

    @filename = "Growstuff-#{specifics}Plantings-#{Time.zone.now.to_fs(:number)}.csv"
    respond_with(@plantings)
  end

  def show
    @photos = @planting.photos.includes(:owner).order(date_taken: :desc).paginate(page: 1, per_page: 12)
    # The cards show the owner, the crop and the plant part, so load them with
    # the records. Not :photos — Photo's owner association carries a condition
    # on discarded members, which turns the eager load into an INNER JOIN and
    # drops every harvest that has no photo.
    @harvests = @planting.harvests.includes(:owner, :crop, :plant_part).recent
    @child_seeds = @planting.child_seeds.includes(:owner, :crop)
    @observations = @planting.observations.includes(:author).newest_first
    @conditions = @planting.conditions.oldest_first.to_a + PlaceCondition.for_planting(@planting).to_a
    @current_jobs = @planting.jobs.active.includes(:owner).order(created_at: :desc)
    @finished_jobs = @planting.jobs.finished.includes(:owner).order(created_at: :desc)
    load_weather
    @packet_jobs = PacketJobs.new(@planting) if current_member && current_member == @planting.owner
    @crop = @planting.crop

    @neighbours = @planting.nearby_same_crop
      .where.not(id: @planting.id)
      .includes(:owner, :crop, :garden)
      .limit(6)

    if @planting.finished? && @planting.garden.plantings.current.none? && (@planting.updated_at + 2.weeks) > Time.zone.now
      @cultivate_soil_link = new_job_path(name: 'Cultivate soil', garden_id: @planting.garden_id,
                                          description: "Recently finished #{@planting.crop.name} planting. Prepare for next planting.")
    end

    respond_with @planting
  end

  def new
    @planting = Planting.new(
      planted_at: Time.zone.today,
      owner:      current_member,
      garden:     current_member.gardens.first
    )
    @seed = Seed.find_by(slug: params[:seed_id]) if params[:seed_id]
    @planting.variety = @seed.variety if @seed
    @crop = Crop.approved.find_by(id: params[:crop_id]) || Crop.new
    if params[:garden_id]
      @planting.garden = Garden.find_by(
        owner: current_member,
        id:    params[:garden_id]
      )
      # Arrived from a garden (e.g. "Plant something here"): no need to ask which.
      @garden_locked = @planting.garden.present?
    end

    respond_with @planting
  end

  def edit
    # the following are needed to display the form but aren't used
    @crop = Crop.new
    @gardens = @planting.owner.gardens.active.order_by_name
    return unless request.format.json?

    render json: PlantingFormSerializer.new(@planting).as_json.merge(origin: helpers.planting_origin_form_props(@planting))
  end

  def create
    @planting = Planting.new(planting_params)
    @planting.planted_at = Time.zone.now if @planting.planted_at.blank?
    @planting.owner = current_member
    @planting.crop = @planting.parent_seed.crop if @planting.parent_seed.present?
    # Only into your own gardens. A missing garden is left to the validation.
    authorize! :update, @planting.garden if @planting.garden.present?
    use_up_seeds if @planting.save && params[:use_seeds].present?
    return render_card_json(status: :created, packet_jobs: packet_jobs_question) if request.format.json?

    respond_with @planting
  end

  def update
    attributes = planting_params
    if attributes[:parent_seed_id].present? && attributes[:parent_seed_id].to_s != @planting.parent_seed_id.to_s
      current_member.seeds.find(attributes[:parent_seed_id])
    end
    if attributes.key?(:planted_from)
      attributes[:parent_seed_id] = nil unless attributes[:planted_from] == 'seed'
      attributes.delete(:seedling_attributes) unless attributes[:planted_from] == 'seedling'
    end
    @planting.update(attributes)
    return render_card_json(status: :ok) if request.format.json?

    respond_with @planting
  end

  def destroy
    @planting.destroy
    respond_with @planting, location: @planting.garden
  end

  # Moves the planting to another garden, keeping a record of where it was.
  def transplant
    # The `load_and_authorize_resource` in DataController will handle finding the
    # planting and authorizing the action.
    # We still need to authorize the new garden
    new_garden = Garden.find(params[:garden_id])
    authorize! :update, new_garden

    source = @planting
    @planting = source.transplant_to(new_garden, on: transplanted_on, quantity: params[:quantity])

    respond_to do |format|
      if @planting.errors.empty?
        format.html { redirect_to @planting, notice: t('messages.transplant_success') }
        format.json { render json: { url: planting_path(@planting), garden: garden_card(@planting.garden) } }
      else
        format.html { redirect_to source, alert: t('messages.transplant_error', errors: @planting.errors.full_messages.to_sentence) }
        format.json { render json: { errors: @planting.errors.to_hash }, status: :unprocessable_content }
      end
    end
  end

  private

  # Behind the planting_weather feature switch. Seedlings still in the nursery get a note saying why there is no weather, and
  # none of the work.
  def load_weather
    return unless Feature.enabled?(:planting_weather, current_member)
    return @weather_status = :nursery if @planting.in_nursery?

    @weather = @planting.weather_readings.select(*WeatherReading::CHARTED).to_a
    @expected_weather = @planting.expected_weather_readings(after: @weather.last&.date)
    @weather_status = weather_status
    @frost = PlantingFrost.for(@planting, readings: @weather)
  end

  # What the page says about weather: the charts, a request for a location from whoever can give one, or that it is on its way.
  # A planting with nothing observed yet still gets charts when there is last year's weather to expect.
  def weather_status
    return :charts if @weather.any? || @expected_weather.any?
    return :pending if @planting.weather_pending?

    :needs_location if @planting.planted? && !@planting.weather_located? && can?(:edit, @planting.garden)
  end

  # Sowing from a packet takes the seeds sown out of it, if it says how many it has.
  def use_up_seeds
    seed = @planting.parent_seed
    return unless seed&.owner == current_member && seed.quantity && @planting.quantity

    seed.update(quantity: [seed.quantity - @planting.quantity, 0].max)
  end

  # The day they went into the garden: today unless the member says otherwise.
  def transplanted_on
    params[:date].present? ? Date.parse(params[:date].to_s) : Time.zone.today
  rescue Date::Error
    Time.zone.today
  end

  # Used by the React garden cards, which replace the garden's card with the
  # returned one, so a new or changed planting shows without a page reload.
  def render_card_json(status:, **more)
    if @planting.errors.empty? && @planting.persisted?
      render json: { garden: garden_card(@planting.garden), **more.compact }, status: status
    else
      render json: { errors: @planting.errors }, status: :unprocessable_content
    end
  end

  # For the sowing dialog to ask about the jobs on the seed's packet, if there are any.
  def packet_jobs_question
    count = @planting.persisted? ? PacketJobs.new(@planting).size : 0
    return if count.zero?

    { question: t('plantings.packet_jobs.question', count:), see: t('plantings.packet_jobs.see'),
      url: planting_path(@planting, anchor: 'packet-jobs') }
  end

  def garden_card(garden)
    GardenCardSerializer.collection([garden], ability: current_ability, show_owner: false).first
  end

  def update_crop_medians
    @planting.crop.update_lifespan_medians if @planting.crop.present?
  end

  def update_planting_medians
    @planting.update_harvest_days!
  end

  def planting_params
    params[:planted_at] = parse_date(params[:planted_at]) if params[:planted_at]
    params.require(:planting).permit(
      :crop_id, :alternate_name_id, :variety, :description, :garden_id, :planted_at,
      :parent_seed_id,
      :quantity, :sunniness, :planted_from, :hardiness, :finished,
      :finished_at, :failed, :overall_rating,
      seedling_attributes: %i(source supplier label_text)
    )
  end

  def plantings
    p = if @owner
          @owner.plantings
        elsif @crop
          @crop.plantings
        else
          Planting
        end
    p = p.current unless @show_all
    p.joins(:owner, :crop, :garden)
      .order(created_at: :desc)
      .includes(:crop, :owner, :garden)
      .paginate(page: params[:page])
  end

  def specifics
    if @owner.present?
      "#{@owner.to_param}-"
    elsif @crop.present?
      "#{@crop.to_param}-"
    end
  end
end

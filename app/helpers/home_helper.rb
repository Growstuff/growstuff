# frozen_string_literal: true

module HomeHelper
  # How long ago something happened, in words. Dates have no time of day, and
  # time_ago_in_words reads one as midnight, so something done today would be
  # "19 hours ago"; a date is described by the day instead.
  def ago_in_words(value)
    return t('home.dashboard.relative.ago', time: time_ago_in_words(value)) if value.respond_to?(:hour)

    days = (Time.zone.today - value.to_date).to_i
    case days
    when ..0 then t('home.dashboard.relative.today')
    when 1 then t('home.dashboard.relative.yesterday')
    else t('home.dashboard.relative.ago', time: distance_of_time_in_words(value.to_date, Time.zone.today))
    end
  end

  # "3 plantings, 1 harvest and 2 updates", from ActiveNeighbours::Person#counts, in the same order every time.
  def activity_summary(counts)
    words = [*ActiveNeighbours::COUNTED_APART, 'update'].filter_map do |kind|
      t("home.dashboard.activity.counts.#{kind}", count: counts[kind]) if counts[kind]
    end
    words.to_sentence(last_word_connector: t('support.array.two_words_connector'))
  end

  # What the planting dialogs on the home page need to know about each planting
  # the member could pick: where to find it, when it was planted, whether it is
  # ready, and the crop's name and the ids of the crops it is a kind of, so it can be found from its parent crop.
  def planting_picker_props(dashboard)
    ancestors = Hash.new { |known, crop| known[crop] = crop.self_and_ancestor_ids }
    dashboard.harvest_choices.map do |planting|
      { id: planting.id, url: planting_path(slug: planting.slug), planted_at: planting.planted_at&.iso8601,
        ready: dashboard.ready.include?(planting),
        crop: { id: planting.crop_id, name: planting.crop_name, ancestor_ids: ancestors[planting.crop] },
        garden: planting.garden&.name, thumbnail: planting.thumbnail_url || image_path(placeholder_image) }
    end
  end

  # "October", or "Oct" when abbreviated, for a month number.
  def month_name(month, abbreviated: false)
    I18n.l(Date.new(2000, month, 1), format: abbreviated ? '%b' : '%B')
  end

  def current_month_name
    month_name(Time.zone.today.month)
  end

  # "Plant something" as a dialog over the page, planting in the member's first
  # garden, or in the one they choose when they have several. A member with no garden yet has nowhere to plant, so they get the
  # page that asks for one. Options: sublabel, wrapper_class, and a crop to open
  # with that crop already chosen.
  def plant_picker(dashboard, label:, button_class:, **options)
    crop = options[:crop]
    garden = dashboard.gardens.first
    return link_to(label, new_planting_path(crop_id: crop&.id), class: button_class) unless garden

    props = { label:, sublabel: options[:sublabel], buttonClass: button_class, garden: { id: garden.id, name: garden.name },
              varietyLabel: t('plantings.form.variety_optional'),
             gardens: dashboard.gardens.map { |each| { id: each.id, name: each.name } } }
    props[:crop] = { id: crop.id, name: crop.name } if crop
    react_component('PlantPicker', props, class: options[:wrapper_class])
  end

  # The first-steps bar follows a signed-in member round the site until they
  # have planted something or planned a job. It stays off the home page, which
  # has the same steps in full, and off the forms where they are doing it.
  def first_steps_bar?
    return @first_steps_bar if defined?(@first_steps_bar)

    @first_steps_bar = first_steps_bar_wanted?
  end

  def first_steps_bar_wanted?
    return false unless member_signed_in? && current_member.tos_agreement?
    return false if controller_name == 'home' && action_name == 'index'
    return false if %w(plantings jobs).include?(controller_name) && %w(new create).include?(action_name)

    current_member.first_steps_todo?
  end

  # A green-headed white box on the home page: a title, an optional link or
  # button on the right of the header, and whatever the block holds.
  def home_section(title, action: nil, &)
    content_tag(:section, class: 'home-section') do
      safe_join([
                  content_tag(:div, class: 'home-section-head') { safe_join([content_tag(:h2, title), action]) },
                  capture(&)
                ])
    end
  end
end

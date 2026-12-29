# frozen_string_literal: true

module SeedSuggestionsHelper
  LABELS = {
    'variety' => 'ui.variety', 'batch_number' => 'ui.batch_number', 'brand' => 'ui.brand', 'barcode' => 'ui.barcode',
    'quantity' => 'ui.quantity', 'sow_months' => 'ui.when_to_sow', 'how_to_sow' => 'ui.how_to_sow',
    'germination' => 'ui.germination', 'maturity' => 'ui.maturity', 'row_spacing' => 'ui.row_spacing',
    'plant_before' => 'ui.plant_before', 'heirloom' => 'ui.heirloom_or_hybrid', 'organic' => 'ui.organic_fact',
    'gmo' => 'ui.gmo_fact', 'hardiness' => 'suggestions.hardiness', 'notes' => 'ui.notes'
  }.freeze

  # CropBot's picture, beside what it has to say.
  def cropbot_avatar
    cropbot = Member.cropbot
    avatar_image(cropbot, 40, class: 'seed-suggestions-cropbot') if cropbot
  end

  # When a job on a packet is due, and whether that is only our estimate.
  def packet_job_due(offer)
    return t('plantings.packet_jobs.no_date') unless offer.due_date

    t("plantings.packet_jobs.#{offer.estimated? ? 'about' : 'due'}", date: l(offer.due_date, format: '%-d %B'))
  end

  def seed_suggestion_label(group)
    t("seeds.#{LABELS.fetch(group)}")
  end

  # What a seed says for one of the SeedSuggestions groups, in words.
  def seed_suggestion_text(seed, group)
    case group
    when 'sow_months' then sow_months_text(seed.sow_months)
    when 'germination' then days_with_unit(seed.germination_days_min, seed.germination_days_max)
    when 'maturity' then days_with_unit(seed.days_until_maturity_min, seed.days_until_maturity_max)
    when 'row_spacing' then "#{seed.row_spacing} #{t('seeds.ui.cm')}"
    when 'hardiness' then t("seeds.hardiness.#{seed.hardiness}")
    when 'heirloom', 'organic', 'gmo' then seed.public_send(group).upcase_first
    else seed.public_send(SeedSuggestions::GROUPS[group].first).to_s
    end
  end

  private

  def days_with_unit(min, max)
    "#{days_range_text(min, max)} #{t('seeds.ui.days')}"
  end
end

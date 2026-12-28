# frozen_string_literal: true

module PlantingOriginFormHelper
  # The edit page and garden-card dialog save the origin with the rest of the form.
  def planting_origin_form_props(planting)
    seeds = planting.owner.seeds.includes(:crop).order(created_at: :desc).to_a
    seeds |= [planting.parent_seed] if planting.parent_seed
    {
      initial_value:    {
        planted_from:        planting.planted_from.presence || ('seed' if planting.parent_seed),
        parent_seed_id:      planting.parent_seed_id,
        seedling_attributes: planting.seedling&.attributes&.slice('source', 'supplier', 'label_text') || {}
      },
      kinds:            Planting::PLANTED_FROM_VALUES.map do |value|
        { value: value, label: t("plantings.origin.kinds.#{planted_from_key(value)}") }
      end,
      seeds:            seeds.map do |seed|
        name = [seed.crop.name, seed.variety, seed.batch_number, planting_origin_seed_detail(seed)].compact_blank.join(' · ')
        { id: seed.id, name: name }
      end,
      seedling_sources: origin_options(PlantingSeedling::SOURCES, 'seedling_sources'),
      labels:           t('plantings.origin.form').merge(
        grown_from: t('plantings.origin.grown_from'), not_recorded: t('plantings.origin.not_recorded'),
        supplier: t('plantings.origin.dialog.supplier'), label_text: t('plantings.origin.dialog.label_text')
      )
    }
  end
end

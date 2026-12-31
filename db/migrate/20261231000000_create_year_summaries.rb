# frozen_string_literal: true

class CreateYearSummaries < ActiveRecord::Migration[8.1]
  def change
    create_table :year_summaries, comment: "A member's gardening over one edition's period, for their year in the garden." do |t|
      t.references :member, null: false, foreign_key: true, index: false
      t.string :edition, null: false, comment: 'Which summary it is, such as calendar-2026 or matariki-2027.'
      t.date :period_start, null: false, comment: 'The first day the summary covers.'
      t.date :period_end, null: false, comment: 'The last day the summary covers.'
      t.jsonb :stats, null: false, default: {}, comment: 'The figures for each card of the story, worked out by YearStats.'
      t.string :gardener_type, comment: 'The gardener type they were given, such as experimenter.'
      t.string :runner_up_type, comment: 'A second type they scored well in, when there is one.'
      t.datetime :generated_at, null: false, comment: 'When the figures were worked out.'
      t.datetime :notified_at, comment: 'When the member was told it was ready, so they are told once.'
      t.timestamps
      t.index %i(member_id edition), unique: true
      t.index :edition
    end
  end
end

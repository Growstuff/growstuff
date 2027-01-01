# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2027_01_01_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"
  enable_extension "unaccent"

  create_table "account_deletion_confirmations", force: :cascade do |t|
    t.integer "member_id", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.index ["expires_at"], name: "index_account_deletion_confirmations_on_expires_at"
    t.index ["member_id"], name: "index_account_deletion_confirmations_on_member_id"
    t.index ["token_digest"], name: "index_account_deletion_confirmations_on_token_digest", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "alternate_names", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "creator_id", null: false
    t.integer "crop_id", null: false
    t.string "language"
    t.string "name", null: false
    t.virtual "normalised_name", type: :text, as: "translate(lower((name)::text), 'àáâãäåāçćčèéêëēėęìíîïīįłñńòóôõöøōùúûüūýÿžźż'::text, 'aaaaaaaccceeeeeeeiiiiiilnnooooooouuuuuyyzzz'::text)", stored: true
    t.datetime "updated_at", precision: nil
    t.index ["creator_id"], name: "index_alternate_names_on_creator_id"
    t.index ["crop_id"], name: "index_alternate_names_on_crop_id"
    t.index ["language"], name: "index_alternate_names_on_language"
    t.index ["normalised_name"], name: "index_alternate_names_on_normalised_name", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "animal_eggs", force: :cascade do |t|
    t.bigint "domesticated_animal_id", null: false
    t.date "laid_on", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["domesticated_animal_id", "laid_on"], name: "index_animal_eggs_on_domesticated_animal_id_and_laid_on", unique: true
  end

  create_table "animal_tags", force: :cascade do |t|
    t.bigint "domesticated_animal_id", null: false
    t.string "taggable_type", null: false
    t.bigint "taggable_id", null: false
    t.index ["domesticated_animal_id"], name: "index_animal_tags_on_domesticated_animal_id"
    t.index ["taggable_type", "taggable_id", "domesticated_animal_id"], name: "index_animal_tags_unique", unique: true
    t.index ["taggable_type", "taggable_id"], name: "index_animal_tags_on_taggable"
  end

  create_table "animal_weights", force: :cascade do |t|
    t.bigint "domesticated_animal_id", null: false
    t.date "weighed_on", null: false
    t.decimal "weight_quantity", precision: 9, scale: 3, null: false
    t.string "weight_unit", null: false
    t.decimal "si_weight", precision: 10, scale: 4, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["domesticated_animal_id", "weighed_on"], name: "index_animal_weights_on_domesticated_animal_id_and_weighed_on", unique: true
  end

  create_table "australian_food_classification_data", force: :cascade do |t|
    t.decimal "acetic_acid_g"
    t.decimal "added_sugars_g"
    t.decimal "alanine_mg"
    t.decimal "alanine_mg_gn"
    t.decimal "alcohol_g"
    t.decimal "alpha_carotene_ug"
    t.decimal "alpha_tocopherol_mg"
    t.decimal "alpha_tocotrienol_mg"
    t.decimal "aluminium_al_ug"
    t.decimal "antimony_sb_ug"
    t.decimal "arginine_mg"
    t.decimal "arginine_mg_gn"
    t.decimal "arsenic_as_ug"
    t.decimal "ash_g"
    t.decimal "aspartic_acid_mg"
    t.decimal "aspartic_acid_mg_gn"
    t.decimal "available_carbohydrate_with_sugar_alcohols_g"
    t.decimal "available_carbohydrate_without_sugar_alcohols_g"
    t.decimal "beta_carotene_equivalents_provitamin_a_ug"
    t.decimal "beta_carotene_ug"
    t.decimal "beta_tocopherol_mg"
    t.decimal "beta_tocotrienol_mg"
    t.decimal "biotin_b7_ug"
    t.decimal "c10_1_g"
    t.decimal "c10_1_t"
    t.decimal "c10_g"
    t.decimal "c10_t"
    t.decimal "c11_g"
    t.decimal "c11_t"
    t.decimal "c12_1_g"
    t.decimal "c12_1_t"
    t.decimal "c12_2_g"
    t.decimal "c12_2_t"
    t.decimal "c12_g"
    t.decimal "c12_t"
    t.decimal "c13_g"
    t.decimal "c13_t"
    t.decimal "c14_1_g"
    t.decimal "c14_1_t"
    t.decimal "c14_g"
    t.decimal "c14_t"
    t.decimal "c15_1_g"
    t.decimal "c15_1_t"
    t.decimal "c15_g"
    t.decimal "c15_t"
    t.decimal "c16_1_g"
    t.decimal "c16_1_t"
    t.decimal "c16_2w4_mg"
    t.decimal "c16_2w4_t"
    t.decimal "c16_3_g"
    t.decimal "c16_3_t"
    t.decimal "c16_g"
    t.decimal "c16_t"
    t.decimal "c17_1_g"
    t.decimal "c17_1_t"
    t.decimal "c17_g"
    t.decimal "c17_t"
    t.decimal "c18_1_g"
    t.decimal "c18_1_t"
    t.decimal "c18_1w5_mg"
    t.decimal "c18_1w5_t"
    t.decimal "c18_1w6_mg"
    t.decimal "c18_1w6_t"
    t.decimal "c18_1w7_g"
    t.decimal "c18_1w7_t"
    t.decimal "c18_1w9_mg"
    t.decimal "c18_1w9_t"
    t.decimal "c18_2w6_g"
    t.decimal "c18_2w6_t"
    t.decimal "c18_3w3_g"
    t.decimal "c18_3w3_t"
    t.decimal "c18_3w4_g"
    t.decimal "c18_3w4_t"
    t.decimal "c18_3w6_mg"
    t.decimal "c18_3w6_t"
    t.decimal "c18_4w1_g"
    t.decimal "c18_4w1_t"
    t.decimal "c18_4w3_mg"
    t.decimal "c18_4w3_t"
    t.decimal "c18_g"
    t.decimal "c18_t"
    t.decimal "c19_g"
    t.decimal "c19_t"
    t.decimal "c20_1_g"
    t.decimal "c20_1_t"
    t.decimal "c20_1w11_mg"
    t.decimal "c20_1w11_t"
    t.decimal "c20_1w13_mg"
    t.decimal "c20_1w13_t"
    t.decimal "c20_1w9_mg"
    t.decimal "c20_1w9_t"
    t.decimal "c20_2_mg"
    t.decimal "c20_2_t"
    t.decimal "c20_2w6_mg"
    t.decimal "c20_2w6_t"
    t.decimal "c20_3_mg"
    t.decimal "c20_3_t"
    t.decimal "c20_3w3_mg"
    t.decimal "c20_3w3_t"
    t.decimal "c20_3w6_mg"
    t.decimal "c20_3w6_t"
    t.decimal "c20_4_g"
    t.decimal "c20_4_t"
    t.decimal "c20_4w3_mg"
    t.decimal "c20_4w3_t"
    t.decimal "c20_4w6_mg"
    t.decimal "c20_4w6_t"
    t.decimal "c20_5w3_mg"
    t.decimal "c20_5w3_t"
    t.decimal "c20_g"
    t.decimal "c20_t"
    t.decimal "c21_5w3_g"
    t.decimal "c21_5w3_t"
    t.decimal "c21_g"
    t.decimal "c21_t"
    t.decimal "c22_1_g"
    t.decimal "c22_1_t"
    t.decimal "c22_1w11_mg"
    t.decimal "c22_1w11_t"
    t.decimal "c22_1w9_mg"
    t.decimal "c22_1w9_t"
    t.decimal "c22_2_g"
    t.decimal "c22_2_t"
    t.decimal "c22_2w6_mg"
    t.decimal "c22_2w6_t"
    t.decimal "c22_4w6_mg"
    t.decimal "c22_4w6_t"
    t.decimal "c22_5w3_mg"
    t.decimal "c22_5w3_t"
    t.decimal "c22_5w6_g"
    t.decimal "c22_5w6_t"
    t.decimal "c22_6w3_mg"
    t.decimal "c22_6w3_t"
    t.decimal "c22_g"
    t.decimal "c22_t"
    t.decimal "c23_g"
    t.decimal "c23_t"
    t.decimal "c24_1_g"
    t.decimal "c24_1_t"
    t.decimal "c24_1w11_mg"
    t.decimal "c24_1w11_t"
    t.decimal "c24_1w13_mg"
    t.decimal "c24_1w13_t"
    t.decimal "c24_1w9_mg"
    t.decimal "c24_1w9_t"
    t.decimal "c24_g"
    t.decimal "c24_t"
    t.decimal "c25_hydroxy_cholecalciferol_25_oh_d3_ug"
    t.decimal "c25_hydroxy_ergocalciferol_25_oh_d2_ug"
    t.decimal "c4_g"
    t.decimal "c4_t"
    t.decimal "c6_g"
    t.decimal "c6_t"
    t.decimal "c8_g"
    t.decimal "c8_t"
    t.decimal "cadmium_cd_ug"
    t.decimal "caffeine_mg"
    t.decimal "calcium_ca_mg"
    t.decimal "chloride_cl_mg"
    t.decimal "cholecalciferol_d3_ug"
    t.decimal "cholesterol_mg"
    t.decimal "chromium_cr_ug"
    t.decimal "citric_acid_g"
    t.string "classification"
    t.decimal "cobalamin_b12_ug"
    t.decimal "cobalt_co_ug"
    t.decimal "copper_cu_mg"
    t.datetime "created_at", precision: nil, null: false
    t.decimal "cryptoxanthin_ug"
    t.decimal "cystine_plus_cysteine_mg"
    t.decimal "cystine_plus_cysteine_mg_gn"
    t.decimal "delta_tocopherol_mg"
    t.decimal "delta_tocotrienol_mg"
    t.decimal "dextrin_g"
    t.decimal "dietary_folate_equivalents_ug"
    t.decimal "energy_with_dietary_fibre_equated_kj"
    t.decimal "energy_without_dietary_fibre_equated_kj"
    t.decimal "ergocalciferol_d2_ug"
    t.decimal "erythritol_g"
    t.decimal "fat_total_g"
    t.decimal "fluoride_f_ug"
    t.decimal "folate_natural_ug"
    t.decimal "folic_acid_ug"
    t.string "food_name"
    t.decimal "free_sugars_g"
    t.decimal "fructose_g"
    t.decimal "fumaric_acid_g"
    t.decimal "galactose_g"
    t.decimal "gamma_tocopherol_mg"
    t.decimal "gamma_tocotrienol_mg"
    t.decimal "glucose_g"
    t.decimal "glutamic_acid_mg"
    t.decimal "glutamic_acid_mg_gn"
    t.decimal "glycerol_g"
    t.decimal "glycine_mg"
    t.decimal "glycine_mg_gn"
    t.decimal "glycogen_g"
    t.decimal "histidine_mg"
    t.decimal "histidine_mg_gn"
    t.decimal "inulin_g"
    t.decimal "iodine_i_ug"
    t.decimal "iron_fe_mg"
    t.decimal "isoleucine_mg"
    t.decimal "isoleucine_mg_gn"
    t.decimal "lactic_acid_g"
    t.decimal "lactose_g"
    t.decimal "lead_pb_ug"
    t.decimal "leucine_mg"
    t.decimal "leucine_mg_gn"
    t.decimal "lutein_ug"
    t.decimal "lycopene_ug"
    t.decimal "lysine_mg"
    t.decimal "lysine_mg_gn"
    t.decimal "magnesium_mg_mg"
    t.decimal "malic_acid_g"
    t.decimal "maltitol_g"
    t.decimal "maltodextrin_g"
    t.decimal "maltose_g"
    t.decimal "maltotrios_g"
    t.decimal "manganese_mn_mg"
    t.decimal "mannitol_g"
    t.decimal "mercury_hg_ug"
    t.decimal "methionine_mg"
    t.decimal "methionine_mg_gn"
    t.decimal "moisture_water_g"
    t.decimal "molybdenum_mo_ug"
    t.decimal "niacin_b3_mg"
    t.decimal "niacin_derived_equivalents_mg"
    t.decimal "niacin_derived_from_tryptophan_mg"
    t.decimal "nickel_ni_ug"
    t.decimal "nitrogen_g"
    t.decimal "oligosaccharides_g"
    t.decimal "oxalic_acid_g"
    t.decimal "pantothenic_acid_b5_mg"
    t.decimal "phenylalanine_mg"
    t.decimal "phenylalanine_mg_gn"
    t.decimal "phosphorus_p_mg"
    t.decimal "polydextrose_g"
    t.decimal "potassium_k_mg"
    t.decimal "proline_mg"
    t.decimal "proline_mg_gn"
    t.decimal "propionic_acid_g"
    t.decimal "protein_g"
    t.string "public_food_key"
    t.decimal "pyridoxine_b6_mg"
    t.decimal "quinic_acid_g"
    t.decimal "raffinose_g"
    t.decimal "resistant_starch_g"
    t.decimal "retinol_preformed_vitamin_a_ug"
    t.decimal "riboflavin_b2_mg"
    t.decimal "selenium_se_ug"
    t.decimal "serine_mg"
    t.decimal "serine_mg_gn"
    t.decimal "shikimic_acid_g"
    t.decimal "sodium_na_mg"
    t.decimal "sorbitol_g"
    t.decimal "stachyose_g"
    t.decimal "starch_g"
    t.decimal "succinic_acid_g"
    t.decimal "sucrose_g"
    t.decimal "sulphur_s_mg"
    t.decimal "tartaric_acid_g"
    t.decimal "thiamin_b1_mg"
    t.decimal "threonine_mg"
    t.decimal "threonine_mg_gn"
    t.decimal "tin_sn_ug"
    t.decimal "total_dietary_fibre_g"
    t.decimal "total_folates_ug"
    t.decimal "total_long_chain_omega_3_fatty_acids_equated_mg"
    t.decimal "total_long_chain_omega_3_fatty_acids_equated_t"
    t.decimal "total_monounsaturated_fatty_acids_equated_g"
    t.decimal "total_monounsaturated_fatty_acids_equated_t"
    t.decimal "total_polyunsaturated_fatty_acids_equated_g"
    t.decimal "total_polyunsaturated_fatty_acids_equated_t"
    t.decimal "total_saturated_fatty_acids_equated_g"
    t.decimal "total_saturated_fatty_acids_equated_t"
    t.decimal "total_sugars_g"
    t.decimal "total_trans_fatty_acids_imputed_mg"
    t.decimal "total_trans_fatty_acids_imputed_t"
    t.decimal "total_undifferentiated_fatty_acids_mass_basis_basis_mg"
    t.decimal "total_undifferentiated_fatty_acids_t"
    t.decimal "tryptophan_mg"
    t.decimal "tryptophan_mg_gn"
    t.decimal "tyrosine_mg"
    t.decimal "tyrosine_mg_gn"
    t.datetime "updated_at", precision: nil, null: false
    t.decimal "valine_mg"
    t.decimal "valine_mg_gn"
    t.decimal "vitamin_a_retinol_equivalents_ug"
    t.decimal "vitamin_c_mg"
    t.decimal "vitamin_d3_equivalents_ug"
    t.decimal "vitamin_e_mg"
    t.decimal "xanthophyl_ug"
    t.decimal "xylitol_g"
    t.decimal "zinc_zn_mg"
    t.index ["public_food_key"], name: "index_australian_food_classification_data_on_public_food_key"
  end

  create_table "authentications", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "member_id", null: false
    t.string "name"
    t.string "provider", null: false
    t.string "secret"
    t.string "token"
    t.string "uid"
    t.datetime "updated_at", precision: nil
    t.index ["member_id"], name: "index_authentications_on_member_id"
  end

  create_table "blocks", force: :cascade do |t|
    t.bigint "blocked_id"
    t.bigint "blocker_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blocked_id"], name: "index_blocks_on_blocked_id"
    t.index ["blocker_id", "blocked_id"], name: "index_blocks_on_blocker_id_and_blocked_id", unique: true
    t.index ["blocker_id"], name: "index_blocks_on_blocker_id"
  end

  create_table "claims", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "member_id", null: false
    t.text "note"
    t.bigint "stall_seed_id", null: false
    t.datetime "updated_at", null: false
    t.index ["member_id"], name: "index_claims_on_member_id"
    t.index ["stall_seed_id"], name: "index_claims_on_stall_seed_id", unique: true
  end

  create_table "climate_months", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "days", null: false, comment: "How many days of the month the figures are from."
    t.float "latitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.integer "month", null: false, comment: "1 for January to 12 for December."
    t.float "rain_mm", comment: "Rain over those days."
    t.float "soil_temp_c", comment: "The average of the days' mean temperature of the top 7 cm of soil."
    t.float "soil_temp_max_c"
    t.date "soil_temp_max_on"
    t.float "soil_temp_min_c"
    t.date "soil_temp_min_on"
    t.float "temp_max_c", comment: "The hottest day's highest air temperature."
    t.date "temp_max_on"
    t.float "temp_mean_c", comment: "The average of the days' mean air temperature."
    t.float "temp_min_c", comment: "The coldest night's lowest air temperature."
    t.date "temp_min_on"
    t.datetime "updated_at", null: false
    t.integer "year", null: false
    t.index ["latitude", "longitude", "year", "month"], name: "index_climate_months_on_cell_year_and_month", unique: true
  end

  create_table "climate_recents", force: :cascade do |t|
    t.float "latitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.date "starts_on", null: false, comment: "The first day of the 30."
    t.date "ends_on", null: false, comment: "The last day we had weather for."
    t.integer "days", null: false, comment: "How many of the days had an air temperature."
    t.float "temp_mean_c", comment: "The average of those days' mean air temperature."
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["latitude", "longitude"], name: "index_climate_recents_on_cell", unique: true
  end

  create_table "climate_requests", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.float "latitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.datetime "requested_at", null: false, comment: "When the cell was first asked for, so the longest waiting is fetched first."
    t.datetime "updated_at", null: false
    t.index ["latitude", "longitude"], name: "index_climate_requests_on_cell", unique: true
  end

  create_table "comfy_cms_categories", id: :serial, force: :cascade do |t|
    t.string "categorized_type", null: false
    t.string "label", null: false
    t.integer "site_id", null: false
    t.index ["site_id", "categorized_type", "label"], name: "index_cms_categories_on_site_id_and_cat_type_and_label", unique: true
  end

  create_table "comfy_cms_categorizations", id: :serial, force: :cascade do |t|
    t.integer "categorized_id", null: false
    t.string "categorized_type", null: false
    t.integer "category_id", null: false
    t.index ["category_id", "categorized_type", "categorized_id"], name: "index_cms_categorizations_on_cat_id_and_catd_type_and_catd_id", unique: true
  end

  create_table "comfy_cms_files", id: :serial, force: :cascade do |t|
    t.integer "block_id"
    t.datetime "created_at", precision: nil
    t.string "description", limit: 2048
    t.string "file_file_name"
    t.string "label", default: "", null: false
    t.integer "position", default: 0, null: false
    t.integer "site_id", null: false
    t.datetime "updated_at", precision: nil
    t.index ["site_id", "block_id"], name: "index_comfy_cms_files_on_site_id_and_block_id"
    t.index ["site_id", "file_file_name"], name: "index_comfy_cms_files_on_site_id_and_file_file_name"
    t.index ["site_id", "label"], name: "index_comfy_cms_files_on_site_id_and_label"
    t.index ["site_id", "position"], name: "index_comfy_cms_files_on_site_id_and_position"
  end

  create_table "comfy_cms_fragments", id: :serial, force: :cascade do |t|
    t.boolean "boolean", default: false, null: false
    t.text "content"
    t.datetime "created_at", precision: nil
    t.datetime "datetime", precision: nil
    t.string "identifier", null: false
    t.integer "record_id"
    t.string "record_type"
    t.string "tag", default: "text", null: false
    t.datetime "updated_at", precision: nil
    t.index ["identifier"], name: "index_comfy_cms_fragments_on_identifier"
    t.index ["record_id", "record_type"], name: "index_comfy_cms_fragments_on_record_id_and_record_type"
  end

  create_table "comfy_cms_layouts", id: :serial, force: :cascade do |t|
    t.string "app_layout"
    t.text "content"
    t.datetime "created_at", precision: nil
    t.text "css"
    t.string "identifier", null: false
    t.text "js"
    t.string "label", null: false
    t.integer "parent_id"
    t.integer "position", default: 0, null: false
    t.integer "site_id", null: false
    t.datetime "updated_at", precision: nil
    t.index ["parent_id", "position"], name: "index_comfy_cms_layouts_on_parent_id_and_position"
    t.index ["site_id", "identifier"], name: "index_comfy_cms_layouts_on_site_id_and_identifier", unique: true
  end

  create_table "comfy_cms_pages", id: :serial, force: :cascade do |t|
    t.integer "children_count", default: 0, null: false
    t.text "content_cache"
    t.datetime "created_at", precision: nil
    t.string "full_path", null: false
    t.boolean "is_published", default: true, null: false
    t.string "label", null: false
    t.integer "layout_id"
    t.integer "parent_id"
    t.integer "position", default: 0, null: false
    t.integer "site_id", null: false
    t.string "slug"
    t.integer "target_page_id"
    t.datetime "updated_at", precision: nil
    t.index ["parent_id", "position"], name: "index_comfy_cms_pages_on_parent_id_and_position"
    t.index ["site_id", "full_path"], name: "index_comfy_cms_pages_on_site_id_and_full_path"
  end

  create_table "comfy_cms_revisions", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.text "data"
    t.integer "record_id", null: false
    t.string "record_type", null: false
    t.index ["record_type", "record_id", "created_at"], name: "index_cms_revisions_on_rtype_and_rid_and_created_at"
  end

  create_table "comfy_cms_sites", id: :serial, force: :cascade do |t|
    t.string "hostname", null: false
    t.string "identifier", null: false
    t.string "label", null: false
    t.string "locale", default: "en", null: false
    t.string "path"
    t.index ["hostname"], name: "index_comfy_cms_sites_on_hostname"
  end

  create_table "comfy_cms_snippets", id: :serial, force: :cascade do |t|
    t.text "content"
    t.datetime "created_at", precision: nil
    t.string "identifier", null: false
    t.string "label", null: false
    t.integer "position", default: 0, null: false
    t.integer "site_id", null: false
    t.datetime "updated_at", precision: nil
    t.index ["site_id", "identifier"], name: "index_comfy_cms_snippets_on_site_id_and_identifier", unique: true
    t.index ["site_id", "position"], name: "index_comfy_cms_snippets_on_site_id_and_position"
  end

  create_table "comfy_cms_translations", force: :cascade do |t|
    t.text "content_cache"
    t.datetime "created_at", precision: nil, null: false
    t.boolean "is_published", default: true, null: false
    t.string "label", null: false
    t.integer "layout_id"
    t.string "locale", null: false
    t.integer "page_id", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["is_published"], name: "index_comfy_cms_translations_on_is_published"
    t.index ["locale"], name: "index_comfy_cms_translations_on_locale"
    t.index ["page_id"], name: "index_comfy_cms_translations_on_page_id"
  end

  create_table "comments", id: :serial, force: :cascade do |t|
    t.integer "author_id", null: false
    t.text "body", null: false
    t.integer "commentable_id", null: false
    t.string "commentable_type"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["author_id"], name: "index_comments_on_author_id"
    t.index ["commentable_type", "commentable_id"], name: "index_comments_on_commentable_type_and_commentable_id"
  end

  create_table "conversation_participants", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.bigint "member_id", null: false
    t.datetime "last_read_at"
    t.datetime "trashed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "member_id"], name: "index_participants_on_conversation_and_member", unique: true
    t.index ["conversation_id"], name: "index_conversation_participants_on_conversation_id"
    t.index ["member_id", "trashed_at"], name: "index_conversation_participants_on_member_id_and_trashed_at"
    t.index ["member_id"], name: "index_conversation_participants_on_member_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.string "subject", default: "", null: false
    t.string "topic_type"
    t.bigint "topic_id"
    t.datetime "last_message_at", null: false
    t.integer "mailboxer_conversation_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mailboxer_conversation_id"], name: "index_conversations_on_mailboxer_conversation_id", unique: true
    t.index ["topic_type", "topic_id"], name: "index_conversations_on_topic"
  end

  create_table "crop_companions", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.integer "crop_a_id", null: false
    t.integer "crop_b_id", null: false
    t.string "source_url"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["crop_a_id", "crop_b_id"], name: "index_crop_companions_on_crop_a_id_and_crop_b_id"
  end

  create_table "crop_dismissals", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "crop_id", null: false
    t.bigint "member_id", null: false
    t.datetime "updated_at", null: false
    t.index ["crop_id"], name: "index_crop_dismissals_on_crop_id"
    t.index ["member_id", "crop_id"], name: "index_crop_dismissals_on_member_id_and_crop_id", unique: true
  end

  create_table "crop_job_steps", force: :cascade do |t|
    t.string "anchor", default: "planting_out", null: false
    t.datetime "created_at", null: false
    t.bigint "crop_job_template_id", null: false
    t.string "direction", default: "after", null: false
    t.string "external_uri"
    t.string "name", null: false
    t.integer "offset_amount", default: 0, null: false
    t.string "offset_unit", default: "weeks", null: false
    t.integer "position", default: 0, null: false
    t.string "repeat", default: "once", null: false
    t.datetime "updated_at", null: false
    t.index ["crop_job_template_id"], name: "index_crop_job_steps_on_crop_job_template_id"
  end

  create_table "crop_job_templates", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "creator_id"
    t.bigint "crop_id", null: false
    t.string "name", null: false
    t.string "season", default: "any", null: false
    t.string "status", default: "draft", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_crop_job_templates_on_creator_id"
    t.index ["crop_id"], name: "index_crop_job_templates_on_crop_id"
  end

  create_table "crop_posts", id: false, force: :cascade do |t|
    t.integer "crop_id"
    t.integer "post_id"
    t.index ["crop_id", "post_id"], name: "index_crop_posts_on_crop_id_and_post_id"
    t.index ["crop_id"], name: "index_crop_posts_on_crop_id"
  end

  create_table "crops", id: :serial, force: :cascade do |t|
    t.string "approval_status", default: "approved"
    t.datetime "created_at", precision: nil
    t.integer "creator_id"
    t.integer "days_until_maturity_max", comment: "Days from sowing to harvest, at most."
    t.integer "days_until_maturity_min", comment: "Days from sowing to harvest, at least."
    t.float "default_diameter"
    t.text "description"
    t.bigint "ecocrop_data_id", comment: "The EcoCrop record for this crop, matched by scientific name."
    t.string "en_wikipedia_url"
    t.string "en_youtube_url"
    t.integer "germination_days_max", comment: "Days to germinate, at most."
    t.integer "germination_days_min", comment: "Days to germinate, at least."
    t.integer "growing_degree_days"
    t.string "hardiness", default: "unknown", null: false, comment: "tender, half_hardy, hardy or unknown."
    t.string "hardiness_source", comment: "Where hardiness came from: seed_packets or manual. A manual one is not overwritten."
    t.string "harvest_style", comment: "'single' when the whole plant is harvested once, 'repeated' when it keeps producing. Empty when unknown."
    t.integer "harvests_count", default: 0
    t.integer "height"
    t.string "icon"
    t.integer "median_days_to_first_harvest"
    t.integer "median_days_to_last_harvest"
    t.float "median_days_until_maturity_max", comment: "Days from sowing to harvest, the median of the packets maximums."
    t.float "median_days_until_maturity_min", comment: "Days from sowing to harvest, the median of the packets minimums."
    t.float "median_germination_days_max", comment: "Days to germinate, the median of the packets maximums."
    t.float "median_germination_days_min", comment: "Days to germinate, the median of the packets minimums."
    t.integer "median_lifespan"
    t.float "median_row_spacing", comment: "Centimetres between rows, the median of the seed packets."
    t.integer "median_sow_months", default: [], null: false, comment: "Months, 1 to 12, to sow in the southern hemisphere, from the seed packets.", array: true
    t.string "name", null: false
    t.virtual "normalised_name", type: :text, as: "translate(lower((name)::text), 'àáâãäåāçćčèéêëēėęìíîïīįłñńòóôõöøōùúûüūýÿžźż'::text, 'aaaaaaaccceeeeeeeiiiiiilnnooooooouuuuuyyzzz'::text)", stored: true
    t.jsonb "openfarm_data"
    t.integer "parent_id"
    t.boolean "perennial", default: false
    t.integer "photo_associations_count", default: 0
    t.integer "plantings_count", default: 0
    t.string "public_food_key"
    t.text "reason_for_rejection"
    t.text "rejection_notes"
    t.text "request_notes"
    t.integer "requester_id"
    t.integer "row_spacing"
    t.string "slug"
    t.integer "sow_months", default: [], null: false, comment: "Months, 1 to 12, to sow in the southern hemisphere. The northern hemisphere is six months on.", array: true
    t.string "sowing_method"
    t.integer "spread"
    t.string "sun_requirements"
    t.datetime "updated_at", precision: nil
    t.index ["creator_id"], name: "index_crops_on_creator_id"
    t.index ["ecocrop_data_id"], name: "index_crops_on_ecocrop_data_id"
    t.index ["name"], name: "index_crops_on_name"
    t.index ["normalised_name"], name: "index_crops_on_normalised_name", opclass: :gin_trgm_ops, using: :gin
    t.index ["parent_id"], name: "index_crops_on_parent_id"
    t.index ["public_food_key"], name: "index_crops_on_public_food_key"
    t.index ["requester_id"], name: "index_crops_on_requester_id"
    t.index ["slug"], name: "index_crops_on_slug", unique: true
  end

  create_table "day_updates", force: :cascade do |t|
    t.bigint "owner_id", null: false
    t.date "day", null: false
    t.integer "comments_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id", "day"], name: "index_day_updates_on_owner_id_and_day", unique: true
  end

  create_table "domesticated_animals", force: :cascade do |t|
    t.string "name", null: false
    t.string "species", null: false
    t.string "category", null: false
    t.string "description"
    t.date "date_of_birth"
    t.date "date_of_death"
    t.string "biological_sex"
    t.bigint "owner_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "alignment"
    t.boolean "meat_animal", default: false, null: false
    t.boolean "dairy_animal", default: false, null: false
    t.string "breed"
    t.boolean "fibre_animal", default: false, null: false
    t.string "kept_for"
    t.boolean "lays_eggs", default: false, null: false
    t.index ["owner_id"], name: "index_domesticated_animals_on_owner_id"
  end

  create_table "ecocrop_data", force: :cascade do |t|
    t.integer "ecoportcode"
    t.string "scientificname"
    t.string "auth"
    t.string "famname"
    t.string "syno", default: [], array: true
    t.string "comname", default: [], array: true
    t.string "lifo", default: [], array: true
    t.string "habi", default: [], array: true
    t.string "lispa", default: [], array: true
    t.string "phys", default: [], array: true
    t.string "cat", default: [], array: true
    t.string "plat", default: [], array: true
    t.string "prosy", default: [], array: true
    t.integer "topmn"
    t.integer "topmx"
    t.integer "tmin"
    t.integer "tmax"
    t.integer "ktmp"
    t.integer "ktmpr"
    t.integer "ropmn"
    t.integer "ropmx"
    t.integer "rmin"
    t.integer "rmax"
    t.integer "gmin"
    t.integer "gmax"
    t.decimal "phopmn"
    t.decimal "phopmx"
    t.decimal "phmin"
    t.decimal "phmax"
    t.decimal "latopmn"
    t.decimal "latopmx"
    t.decimal "latmn"
    t.decimal "latmx"
    t.integer "altmx"
    t.string "liopmn"
    t.string "liopmx"
    t.string "limn"
    t.string "limx"
    t.string "dep"
    t.string "depr"
    t.string "text", default: [], array: true
    t.string "textr", default: [], array: true
    t.string "fer"
    t.string "ferr"
    t.string "tox"
    t.string "toxr"
    t.string "sal"
    t.string "salr"
    t.string "dra", default: [], array: true
    t.string "drar", default: [], array: true
    t.string "photo", default: [], array: true
    t.string "cliz", default: [], array: true
    t.string "abitol", default: [], array: true
    t.string "abisus", default: [], array: true
    t.string "intri", default: [], array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ecoportcode"], name: "index_ecocrop_data_on_ecoportcode", unique: true
    t.index ["scientificname"], name: "index_ecocrop_data_on_scientificname"
  end

  create_table "flipper_features", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_flipper_features_on_key", unique: true
  end

  create_table "flipper_gates", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "feature_key", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.text "value"
    t.index ["feature_key", "key", "value"], name: "index_flipper_gates_on_feature_key_and_key_and_value", unique: true
  end

  create_table "follows", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "followed_id"
    t.integer "follower_id"
    t.datetime "updated_at", precision: nil
    t.index ["follower_id", "followed_id"], name: "index_follows_on_follower_id_and_followed_id"
  end

  create_table "forums", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.text "description", null: false
    t.string "name", null: false
    t.integer "owner_id", null: false
    t.string "slug"
    t.datetime "updated_at", precision: nil
    t.index ["owner_id"], name: "index_forums_on_owner_id"
    t.index ["slug"], name: "index_forums_on_slug", unique: true
  end

  create_table "frost_stats", force: :cascade do |t|
    t.datetime "computed_at", null: false
    t.datetime "created_at", null: false
    t.float "first_frost_median", comment: "Days into the frost year. Null when the status is rare or unknown."
    t.float "first_frost_p10", comment: "Days into the frost year: an early warning, 1 year in 10 is earlier."
    t.integer "frost_years", default: 0, null: false, comment: "How many of those years had any frost."
    t.float "frost_free_days_median", comment: "Only for the frost status."
    t.float "last_frost_median", comment: "Days into the frost year."
    t.float "last_frost_p90", comment: "Days into the frost year: a safe-to-plant date, 1 year in 10 is later."
    t.float "latitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.string "status", null: false, comment: "frost, possible, rare or unknown: how often the cell has any frost."
    t.float "threshold_c", null: false, comment: "A day at or below this counts as frost."
    t.datetime "updated_at", null: false
    t.integer "years_used", default: 0, null: false, comment: "Complete frost years in the history."
    t.index ["latitude", "longitude", "threshold_c"], name: "index_frost_stats_on_cell_and_threshold", unique: true
  end

  create_table "frost_years", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "first_frost", comment: "Null when the year had no frost."
    t.date "last_frost", comment: "Null when the year had no frost."
    t.float "latitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "lowest_c", comment: "The lowest minimum temperature of the year."
    t.float "threshold_c", null: false, comment: "A day at or below this counts as frost."
    t.datetime "updated_at", null: false
    t.integer "year", null: false, comment: "The frost year, named for the calendar year it ends in."
    t.index ["latitude", "longitude", "threshold_c", "year"], name: "index_frost_years_on_cell_threshold_and_year", unique: true
  end

  create_table "garden_collaborators", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "garden_id"
    t.bigint "member_id"
    t.datetime "updated_at", null: false
    t.index ["garden_id"], name: "index_garden_collaborators_on_garden_id"
    t.index ["member_id", "garden_id"], name: "index_garden_collaborators_on_member_id_and_garden_id", unique: true
    t.index ["member_id"], name: "index_garden_collaborators_on_member_id"
  end

  create_table "garden_types", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.text "name", null: false
    t.text "slug", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["name"], name: "index_garden_types_on_name", unique: true
    t.index ["slug"], name: "index_garden_types_on_slug", unique: true
  end

  create_table "gardens", id: :serial, force: :cascade do |t|
    t.boolean "active", default: true
    t.decimal "area"
    t.string "area_unit"
    t.datetime "created_at", precision: nil
    t.text "description"
    t.boolean "frost_safe", default: false, null: false, comment: "Safe from frost: indoors, a greenhouse, a heated bench. A nursery starts true."
    t.integer "garden_type_id"
    t.integer "grid_columns", default: 10, null: false
    t.integer "grid_rows", default: 10, null: false
    t.float "highest_temp_c"
    t.float "latitude"
    t.jsonb "layout_features", default: [], null: false
    t.datetime "layout_saved_at"
    t.string "location"
    t.string "location_wikidata_id"
    t.float "longitude"
    t.float "lowest_temp_c"
    t.string "name", null: false
    t.boolean "nursery", default: false, null: false
    t.integer "owner_id"
    t.string "slug", null: false
    t.datetime "updated_at", precision: nil
    t.index ["garden_type_id"], name: "index_gardens_on_garden_type_id"
    t.index ["owner_id"], name: "index_gardens_on_owner_id"
    t.index ["owner_id"], name: "index_gardens_on_owner_id_where_nursery", unique: true, where: "nursery"
    t.index ["slug"], name: "index_gardens_on_slug", unique: true
  end

  create_table "gardens_photos", id: false, force: :cascade do |t|
    t.integer "garden_id"
    t.integer "photo_id"
    t.index ["garden_id", "photo_id"], name: "index_gardens_photos_on_garden_id_and_photo_id"
  end

  create_table "harvests", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "crop_id", null: false
    t.text "description"
    t.date "harvested_at"
    t.integer "likes_count", default: 0
    t.integer "owner_id", null: false
    t.integer "comments_count", default: 0
    t.integer "plant_part_id"
    t.integer "planting_id"
    t.decimal "quantity"
    t.float "si_weight"
    t.string "slug"
    t.string "unit"
    t.datetime "updated_at", precision: nil
    t.decimal "weight_quantity"
    t.string "weight_unit"
    t.index ["crop_id"], name: "index_harvests_on_crop_id"
    t.index ["owner_id"], name: "index_harvests_on_owner_id"
    t.index ["plant_part_id"], name: "index_harvests_on_plant_part_id"
    t.index ["planting_id"], name: "index_harvests_on_planting_id"
  end

  create_table "harvests_photos", id: false, force: :cascade do |t|
    t.integer "harvest_id"
    t.integer "photo_id"
    t.index ["harvest_id", "photo_id"], name: "index_harvests_photos_on_harvest_id_and_photo_id"
  end

  create_table "job_idea_dismissals", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "hidden_until", null: false
    t.string "key", null: false
    t.bigint "member_id", null: false
    t.datetime "updated_at", null: false
    t.index ["member_id", "key"], name: "index_job_idea_dismissals_on_member_id_and_key", unique: true
    t.index ["member_id"], name: "index_job_idea_dismissals_on_member_id"
  end

  create_table "jobs", force: :cascade do |t|
    t.string "action"
    t.datetime "created_at", null: false
    t.bigint "crop_job_step_id"
    t.string "description"
    t.date "due_date"
    t.boolean "finished"
    t.datetime "finished_at"
    t.bigint "garden_id"
    t.bigint "jobbable_id"
    t.string "jobbable_type"
    t.integer "likes_count", default: 0
    t.string "name"
    t.bigint "owner_id"
    t.string "slug"
    t.datetime "updated_at", null: false
    t.integer "position", default: 0, null: false
    t.integer "comments_count", default: 0
    t.index ["crop_job_step_id"], name: "index_jobs_on_crop_job_step_id"
    t.index ["garden_id"], name: "index_jobs_on_garden_id"
    t.index ["jobbable_type", "jobbable_id"], name: "index_jobs_on_jobbable"
    t.index ["owner_id"], name: "index_jobs_on_owner_id"
    t.index ["slug"], name: "index_jobs_on_slug", unique: true
  end

  create_table "likes", id: :serial, force: :cascade do |t|
    t.string "categories", array: true
    t.datetime "created_at", precision: nil
    t.integer "likeable_id"
    t.string "likeable_type"
    t.integer "member_id"
    t.datetime "updated_at", precision: nil
    t.index ["likeable_id"], name: "index_likes_on_likeable_id"
    t.index ["likeable_type", "likeable_id"], name: "index_likes_on_likeable_type_and_likeable_id"
    t.index ["member_id"], name: "index_likes_on_member_id"
  end

  create_table "mailboxer_conversation_opt_outs", id: :serial, force: :cascade do |t|
    t.integer "conversation_id"
    t.datetime "created_at", precision: nil, null: false
    t.integer "unsubscriber_id"
    t.string "unsubscriber_type"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["conversation_id"], name: "index_mailboxer_conversation_opt_outs_on_conversation_id"
    t.index ["unsubscriber_id", "unsubscriber_type"], name: "index_mailboxer_conversation_opt_outs_on_unsubscriber_id_type"
  end

  create_table "mailboxer_conversations", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.string "subject", default: ""
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "mailboxer_notifications", id: :serial, force: :cascade do |t|
    t.string "attachment"
    t.text "body"
    t.integer "conversation_id"
    t.datetime "created_at", precision: nil, null: false
    t.boolean "draft", default: false
    t.datetime "expires", precision: nil
    t.boolean "global", default: false
    t.string "notification_code"
    t.integer "notified_object_id"
    t.string "notified_object_type"
    t.integer "sender_id"
    t.string "sender_type"
    t.string "subject", default: ""
    t.string "type"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["conversation_id"], name: "index_mailboxer_notifications_on_conversation_id"
    t.index ["notified_object_id", "notified_object_type"], name: "index_mailboxer_notifications_on_notified_object_id_and_type"
    t.index ["notified_object_type", "notified_object_id"], name: "mailboxer_notifications_notified_object"
    t.index ["sender_id", "sender_type"], name: "index_mailboxer_notifications_on_sender_id_and_sender_type"
    t.index ["type"], name: "index_mailboxer_notifications_on_type"
  end

  create_table "mailboxer_receipts", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.boolean "deleted", default: false
    t.string "delivery_method"
    t.boolean "is_delivered", default: false
    t.boolean "is_read", default: false
    t.string "mailbox_type", limit: 25
    t.string "message_id"
    t.integer "notification_id", null: false
    t.integer "receiver_id"
    t.string "receiver_type"
    t.boolean "trashed", default: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["notification_id"], name: "index_mailboxer_receipts_on_notification_id"
    t.index ["receiver_id", "receiver_type"], name: "index_mailboxer_receipts_on_receiver_id_and_receiver_type"
  end

  create_table "mastodon_clients", force: :cascade do |t|
    t.string "client_id", null: false
    t.text "client_secret", null: false, comment: "Encrypted."
    t.datetime "created_at", null: false
    t.string "domain", null: false
    t.string "redirect_uri", null: false, comment: "The callback URL the client was registered with; a server rejects any other."
    t.datetime "updated_at", null: false
    t.index ["domain"], name: "index_mastodon_clients_on_domain", unique: true
  end

  create_table "median_functions", id: :serial, force: :cascade do |t|
  end

  create_table "member_dismissals", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "dismissed_id", null: false
    t.bigint "member_id", null: false
    t.datetime "updated_at", null: false
    t.index ["dismissed_id"], name: "index_member_dismissals_on_dismissed_id"
    t.index ["member_id", "dismissed_id"], name: "index_member_dismissals_on_member_id_and_dismissed_id", unique: true
  end

  create_table "members", id: :serial, force: :cascade do |t|
    t.text "bio"
    t.string "bluesky_handle"
    t.datetime "confirmation_sent_at", precision: nil
    t.string "confirmation_token"
    t.datetime "confirmed_at", precision: nil
    t.datetime "created_at", precision: nil
    t.datetime "current_sign_in_at", precision: nil
    t.string "current_sign_in_ip"
    t.datetime "discarded_at", precision: nil
    t.string "email"
    t.string "encrypted_password", default: "", null: false
    t.string "facebook_handle"
    t.integer "failed_attempts", default: 0
    t.integer "forums_count"
    t.integer "gardens_count"
    t.integer "harvests_count"
    t.string "instagram_handle"
    t.integer "jobs_count"
    t.datetime "last_sign_in_at", precision: nil
    t.string "last_sign_in_ip"
    t.float "latitude"
    t.string "location"
    t.datetime "locked_at", precision: nil
    t.string "login_name"
    t.float "longitude"
    t.boolean "newsletter", comment: "From when we had a newsletter. Unused now, kept in case we bring it back."
    t.string "other_url"
    t.integer "photos_count"
    t.integer "plantings_count"
    t.string "preferred_avatar_uri"
    t.datetime "remember_created_at", precision: nil
    t.datetime "reset_password_sent_at", precision: nil
    t.string "reset_password_token"
    t.integer "seeds_count"
    t.boolean "send_harvest_reminder", default: true, null: false
    t.boolean "send_notification_email", default: true
    t.boolean "send_planting_reminder", default: true
    t.jsonb "settings", default: {}, null: false
    t.boolean "show_email"
    t.integer "sign_in_count", default: 0
    t.string "slug"
    t.integer "spam_score", default: 0, null: false
    t.boolean "suggest_crops", default: true, null: false
    t.boolean "tos_agreement"
    t.string "unconfirmed_email"
    t.string "unlock_token"
    t.datetime "updated_at", precision: nil
    t.string "website_url"
    t.datetime "planting_reminder_sent_at", comment: "When we last sent the weekly planting reminder, so we can tell who has not heard from us in a while."
    t.index ["confirmation_token"], name: "index_members_on_confirmation_token", unique: true
    t.index ["discarded_at"], name: "index_members_on_discarded_at"
    t.index ["email"], name: "index_members_on_email", unique: true
    t.index ["reset_password_token"], name: "index_members_on_reset_password_token", unique: true
    t.index ["slug"], name: "index_members_on_slug", unique: true
    t.index ["unlock_token"], name: "index_members_on_unlock_token", unique: true
  end

  create_table "members_roles", id: false, force: :cascade do |t|
    t.integer "member_id"
    t.integer "role_id"
    t.index ["member_id", "role_id"], name: "index_members_roles_on_member_id_and_role_id"
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.bigint "sender_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "created_at"], name: "index_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["sender_id"], name: "index_messages_on_sender_id"
  end

  create_table "noticed_events", force: :cascade do |t|
    t.string "type"
    t.string "record_type"
    t.bigint "record_id"
    t.jsonb "params"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "notifications_count"
    t.bigint "actor_id"
    t.index ["actor_id"], name: "index_noticed_events_on_actor_id"
    t.index ["record_type", "record_id"], name: "index_noticed_events_on_record"
  end

  create_table "noticed_notifications", force: :cascade do |t|
    t.string "type"
    t.bigint "event_id", null: false
    t.string "recipient_type", null: false
    t.bigint "recipient_id", null: false
    t.datetime "read_at", precision: nil
    t.datetime "seen_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_noticed_notifications_on_event_id"
    t.index ["recipient_type", "recipient_id"], name: "index_noticed_notifications_on_recipient"
  end

  create_table "notifications", id: :serial, force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", precision: nil
    t.integer "notifiable_id"
    t.string "notifiable_type"
    t.boolean "read", default: false
    t.integer "recipient_id", null: false
    t.integer "sender_id"
    t.string "subject"
    t.datetime "updated_at", precision: nil
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable_type_and_notifiable_id"
    t.index ["recipient_id"], name: "index_notifications_on_recipient_id"
    t.index ["sender_id"], name: "index_notifications_on_sender_id"
  end

  create_table "oauth_access_grants", force: :cascade do |t|
    t.bigint "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.text "resource"
    t.string "code_challenge"
    t.string "code_challenge_method"
    t.bigint "access_token_id"
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.index ["access_token_id"], name: "index_oauth_access_grants_on_access_token_id"
    t.index ["application_id"], name: "index_oauth_access_grants_on_application_id"
    t.index ["resource_owner_id"], name: "index_oauth_access_grants_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_grants_on_token", unique: true
  end

  create_table "oauth_access_tokens", force: :cascade do |t|
    t.bigint "resource_owner_id"
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.string "refresh_token"
    t.string "previous_refresh_token", default: "", null: false
    t.integer "expires_in"
    t.string "scopes"
    t.text "resource"
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.index ["application_id"], name: "index_oauth_access_tokens_on_application_id"
    t.index ["previous_refresh_token", "created_at"], name: "index_oauth_access_tokens_on_previous_refresh_token"
    t.index ["refresh_token"], name: "index_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_tokens_on_token", unique: true
  end

  create_table "oauth_applications", force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret"
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.boolean "confidential", default: true, null: false
    t.datetime "client_id_metadata_materialized_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["uid"], name: "index_oauth_applications_on_uid", unique: true
  end

  create_table "observations", force: :cascade do |t|
    t.bigint "author_id", null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.string "kind"
    t.datetime "observed_at", null: false
    t.bigint "planting_id", null: false
    t.datetime "updated_at", null: false
    t.integer "comments_count", default: 0
    t.index ["author_id"], name: "index_observations_on_author_id"
    t.index ["planting_id", "observed_at"], name: "index_observations_on_planting_id_and_observed_at"
  end

  create_table "orders_products", id: false, force: :cascade do |t|
    t.integer "order_id"
    t.integer "product_id"
    t.index ["order_id", "product_id"], name: "index_orders_products_on_order_id_and_product_id"
  end

  create_table "photo_associations", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.integer "crop_id"
    t.string "label"
    t.integer "photo_id", null: false
    t.integer "photographable_id", null: false
    t.string "photographable_type", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["crop_id"], name: "index_photo_associations_on_crop_id"
    t.index ["photographable_id", "photographable_type", "photo_id"], name: "items_to_photos_idx", unique: true
    t.index ["photographable_id", "photographable_type"], name: "photographable_idx"
  end

  create_table "photos", id: :serial, force: :cascade do |t|
    t.string "author_name", comment: "The photographer, when not the member who added the photo."
    t.string "author_url", comment: "Where to find the photographer, such as their Flickr photostream."
    t.integer "comments_count", default: 0
    t.datetime "created_at", precision: nil
    t.datetime "date_taken", precision: nil
    t.string "fullsize_url", null: false
    t.string "license_name", null: false
    t.string "license_url"
    t.integer "likes_count", default: 0
    t.string "link_url", null: false
    t.datetime "ocr_at", comment: "When ocr_text was read."
    t.string "ocr_engine", comment: "The software that read ocr_text, with its version, so photos it read can be read again."
    t.text "ocr_text", comment: "The text read from the photo of a label, such as the front or back of a seed packet."
    t.integer "owner_id", null: false
    t.string "source"
    t.string "source_id"
    t.string "thumbnail_url", null: false
    t.string "title", null: false
    t.datetime "updated_at", precision: nil
    t.index ["fullsize_url"], name: "index_photos_on_fullsize_url"
    t.index ["owner_id"], name: "index_photos_on_owner_id"
    t.index ["source_id"], name: "index_photos_on_source_id"
    t.index ["thumbnail_url"], name: "index_photos_on_thumbnail_url"
  end

  create_table "photos_plantings", id: false, force: :cascade do |t|
    t.integer "photo_id"
    t.integer "planting_id"
    t.index ["photo_id", "planting_id"], name: "index_photos_plantings_on_photo_id_and_planting_id"
  end

  create_table "photos_seeds", id: false, force: :cascade do |t|
    t.integer "photo_id"
    t.integer "seed_id"
    t.index ["seed_id", "photo_id"], name: "index_photos_seeds_on_seed_id_and_photo_id"
  end

  create_table "place_conditions", force: :cascade do |t|
    t.float "latitude", null: false, comment: "Centre of the weather grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the weather grid cell, in degrees."
    t.string "kind", null: false, comment: "What the weather did: frost, damaging_wind, heavy_rain, extreme_heat or first_snow."
    t.date "occurred_on", null: false
    t.float "value", comment: "The day's figure for the kind: lowest temperature for frost, gust, rain, highest temperature, or snow."
    t.float "threshold", comment: "The limit the day crossed, as it was when the day was recorded."
    t.float "direction_degrees", comment: "Damaging wind: where it blew from, 0 to 360."
    t.float "temp_min_c", comment: "Damaging wind: the day's lowest air temperature in degrees Celsius."
    t.float "temp_max_c", comment: "Damaging wind: the day's highest air temperature in degrees Celsius."
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["latitude", "longitude", "kind", "occurred_on"], name: "index_place_conditions_on_cell_kind_and_day", unique: true
  end

  create_table "plant_parts", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "harvests_count", default: 0
    t.string "name"
    t.string "slug"
    t.datetime "updated_at", precision: nil
    t.index ["slug"], name: "index_plant_parts_on_slug", unique: true
  end

  create_table "planting_conditions", force: :cascade do |t|
    t.bigint "planting_id", null: false
    t.string "kind", null: false, comment: "What the planting went through: frost, killing_cold or killing_heat."
    t.date "occurred_on", null: false
    t.float "value", comment: "The day's lowest air temperature for frost and killing cold, highest for killing heat, in degrees Celsius."
    t.float "threshold", comment: "The limit the day crossed, in degrees Celsius, as it was when the day was recorded."
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["planting_id", "kind", "occurred_on"], name: "index_planting_conditions_on_planting_kind_and_day", unique: true
  end

  create_table "planting_histories", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "ended_on", null: false
    t.bigint "garden_id", null: false
    t.bigint "planting_id", null: false
    t.date "started_on"
    t.datetime "updated_at", null: false
    t.index ["garden_id"], name: "index_planting_histories_on_garden_id"
    t.index ["planting_id"], name: "index_planting_histories_on_planting_id"
  end

  create_table "planting_seedlings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "label_text", comment: "What the label or tag said."
    t.bigint "planting_id", null: false
    t.string "source", comment: "shop, nursery, market, gift or unknown."
    t.string "supplier", comment: "Who sold or gave it, as the member put it."
    t.datetime "updated_at", null: false
    t.index ["planting_id"], name: "index_planting_seedlings_on_planting_id", unique: true
  end

  create_table "plantings", id: :serial, force: :cascade do |t|
    t.integer "alternate_name_id"
    t.integer "comments_count", default: 0
    t.datetime "created_at", precision: nil
    t.integer "crop_id", null: false
    t.integer "days_to_first_harvest"
    t.integer "days_to_last_harvest"
    t.text "description"
    t.boolean "failed", default: false, null: false
    t.boolean "finished", default: false, null: false
    t.date "finished_at"
    t.integer "garden_id", null: false
    t.text "hardiness", default: "unknown", null: false, comment: "tender, half_hardy, hardy or unknown. Unknown goes by the seed, then the crop."
    t.integer "harvests_count", default: 0
    t.integer "lifespan"
    t.integer "likes_count", default: 0
    t.integer "overall_rating"
    t.integer "owner_id"
    t.integer "parent_seed_id"
    t.date "planted_at"
    t.string "planted_from"
    t.integer "quantity"
    t.date "seed_plant_before"
    t.string "short_code", limit: 10
    t.string "slug"
    t.bigint "source_planting_id"
    t.string "sunniness"
    t.datetime "updated_at", precision: nil
    t.string "variety"
    t.index ["alternate_name_id"], name: "index_plantings_on_alternate_name_id"
    t.index ["crop_id"], name: "index_plantings_on_crop_id"
    t.index ["garden_id"], name: "index_plantings_on_garden_id"
    t.index ["owner_id", "short_code"], name: "index_plantings_on_owner_id_and_short_code"
    t.index ["owner_id"], name: "index_plantings_on_owner_id"
    t.index ["parent_seed_id"], name: "index_plantings_on_parent_seed_id"
    t.index ["slug"], name: "index_plantings_on_slug", unique: true
    t.index ["source_planting_id"], name: "index_plantings_on_source_planting_id"
  end

  create_table "plants", force: :cascade do |t|
    t.float "bed_x"
    t.float "bed_y"
    t.datetime "created_at", null: false
    t.float "diameter"
    t.bigint "planting_id", null: false
    t.datetime "updated_at", null: false
    t.index ["planting_id", "bed_x", "bed_y"], name: "index_plants_on_planting_id_and_bed_x_and_bed_y"
  end

  create_table "posts", id: :serial, force: :cascade do |t|
    t.integer "author_id", null: false
    t.text "body", null: false
    t.bigint "card_photo_id"
    t.integer "comments_count", default: 0
    t.datetime "created_at", precision: nil
    t.integer "forum_id"
    t.integer "likes_count", default: 0
    t.datetime "published_at"
    t.string "slug"
    t.string "subject", null: false
    t.datetime "updated_at", precision: nil
    t.string "language"
    t.index ["card_photo_id"], name: "index_posts_on_card_photo_id"
    t.index ["created_at", "author_id"], name: "index_posts_on_created_at_and_author_id"
    t.index ["forum_id"], name: "index_posts_on_forum_id"
    t.index ["published_at"], name: "index_posts_on_published_at"
    t.index ["slug"], name: "index_posts_on_slug", unique: true
  end

  create_table "reminder_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "event", null: false, comment: "What happened: sent or unsubscribed."
    t.string "kind", null: false, comment: "Which reminder: planting_reminder or harvest_reminder."
    t.bigint "member_id", null: false
    t.index ["kind", "event", "created_at"], name: "index_reminder_events_on_kind_and_event_and_created_at"
    t.index ["member_id"], name: "index_reminder_events_on_member_id"
  end

  create_table "roles", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.text "description"
    t.string "name", null: false
    t.string "slug"
    t.datetime "updated_at", precision: nil
    t.index ["slug"], name: "index_roles_on_slug", unique: true
  end

  create_table "scientific_names", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "creator_id"
    t.integer "crop_id", null: false
    t.integer "gbif_key"
    t.string "gbif_rank"
    t.string "gbif_status"
    t.string "name", null: false
    t.virtual "normalised_name", type: :text, as: "translate(lower((name)::text), 'àáâãäåāçćčèéêëēėęìíîïīįłñńòóôõöøōùúûüūýÿžźż'::text, 'aaaaaaaccceeeeeeeiiiiiilnnooooooouuuuuyyzzz'::text)", stored: true
    t.datetime "updated_at", precision: nil
    t.string "wikidata_id"
    t.index ["creator_id"], name: "index_scientific_names_on_creator_id"
    t.index ["crop_id"], name: "index_scientific_names_on_crop_id"
    t.index ["normalised_name"], name: "index_scientific_names_on_normalised_name", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "seeds", id: :serial, force: :cascade do |t|
    t.string "barcode"
    t.string "batch_number"
    t.string "brand"
    t.datetime "created_at", precision: nil
    t.integer "crop_id", null: false
    t.integer "days_until_maturity_max"
    t.integer "days_until_maturity_min"
    t.text "description"
    t.boolean "finished", default: false
    t.date "finished_at"
    t.integer "germination_days_max"
    t.integer "germination_days_min"
    t.text "gmo", default: "unknown"
    t.text "hardiness", default: "unknown", comment: "What the packet says: tender, half_hardy, hardy or unknown."
    t.text "heirloom", default: "unknown"
    t.text "how_to_sow", comment: "How the packet says to sow it, in its words."
    t.text "organic", default: "unknown"
    t.integer "owner_id", null: false
    t.integer "parent_planting_id"
    t.date "plant_before"
    t.integer "quantity"
    t.integer "row_spacing", comment: "Centimetres between rows, as printed on the packet."
    t.date "saved_at"
    t.string "slug"
    t.integer "sow_months", default: [], null: false, comment: "The months, 1 to 12, the packet says to sow in. Empty when it says nothing.", array: true
    t.string "source"
    t.jsonb "suggestions", comment: "What a program read on the packet, for the owner to accept or not. Null until it has been looked at."
    t.string "tradable_to", default: "nowhere"
    t.datetime "updated_at", precision: nil
    t.string "variety"
    t.string "short_code", limit: 10
    t.integer "comments_count", default: 0
    t.index ["crop_id"], name: "index_seeds_on_crop_id"
    t.index ["owner_id", "short_code"], name: "index_seeds_on_owner_id_and_short_code", unique: true
    t.index ["owner_id"], name: "index_seeds_on_owner_id"
    t.index ["parent_planting_id"], name: "index_seeds_on_parent_planting_id"
    t.index ["slug"], name: "index_seeds_on_slug", unique: true
    t.index ["source"], name: "index_seeds_on_source"
  end

  create_table "stall_seeds", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "offer", default: "free", null: false
    t.bigint "seed_id", null: false
    t.bigint "stall_id", null: false
    t.datetime "updated_at", null: false
    t.index ["seed_id", "stall_id"], name: "index_stall_seeds_on_seed_id_and_stall_id", unique: true
    t.index ["stall_id"], name: "index_stall_seeds_on_stall_id"
  end

  create_table "stalls", force: :cascade do |t|
    t.string "claim_area", default: "region", null: false
    t.datetime "created_at", null: false
    t.bigint "member_id", null: false
    t.datetime "opened_at"
    t.boolean "postage", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["member_id"], name: "index_stalls_on_member_id", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "weather_readings", force: :cascade do |t|
    t.float "cloud_cover_percent"
    t.datetime "created_at", null: false
    t.date "date", null: false
    t.float "daylight_seconds"
    t.float "dew_point_c"
    t.float "evapotranspiration_mm", comment: "Reference evapotranspiration: how much water a lawn would lose."
    t.float "feels_like_max_c", comment: "What the day felt like, with wind and humidity."
    t.float "feels_like_mean_c"
    t.float "feels_like_min_c"
    t.float "humidity_percent"
    t.float "latitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "longitude", null: false, comment: "Centre of the grid cell, in degrees."
    t.float "precipitation_hours"
    t.float "pressure_hpa"
    t.float "radiation_mj_m2", comment: "Sunlight energy reaching the ground."
    t.float "rainfall_mm"
    t.float "snowfall_cm"
    t.float "soil_moisture_m3_m3", comment: "Water in the top 7cm of soil, as a fraction of its volume."
    t.float "soil_temp_c", comment: "Mean temperature of the top 7cm of soil."
    t.string "source", null: false, comment: "Where the reading came from, e.g. open-meteo."
    t.float "sunshine_seconds"
    t.float "temp_max_c"
    t.float "temp_mean_c"
    t.float "temp_min_c"
    t.datetime "updated_at", null: false
    t.float "vapour_pressure_deficit_kpa", comment: "How thirsty the air is; high values stress plants."
    t.integer "weather_code", comment: "WMO code for the day, e.g. 2 is partly cloudy."
    t.float "wind_direction_degrees", comment: "Where the wind blew from, 0 to 360."
    t.float "wind_gust_max_kmh"
    t.float "wind_max_kmh"
    t.index ["latitude", "longitude", "date"], name: "index_weather_readings_on_latitude_and_longitude_and_date", unique: true
  end

  add_foreign_key "account_deletion_confirmations", "members"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "animal_eggs", "domesticated_animals"
  add_foreign_key "animal_tags", "domesticated_animals"
  add_foreign_key "animal_weights", "domesticated_animals"
  add_foreign_key "blocks", "members", column: "blocked_id"
  add_foreign_key "blocks", "members", column: "blocker_id"
  add_foreign_key "claims", "members"
  add_foreign_key "claims", "stall_seeds"
  add_foreign_key "conversation_participants", "conversations", on_delete: :cascade
  add_foreign_key "conversation_participants", "members", on_delete: :cascade
  add_foreign_key "crop_dismissals", "crops"
  add_foreign_key "crop_dismissals", "members"
  add_foreign_key "crop_job_steps", "crop_job_templates"
  add_foreign_key "crop_job_templates", "crops"
  add_foreign_key "crop_job_templates", "members", column: "creator_id"
  add_foreign_key "crops", "ecocrop_data", column: "ecocrop_data_id", on_delete: :nullify
  add_foreign_key "day_updates", "members", column: "owner_id"
  add_foreign_key "domesticated_animals", "members", column: "owner_id"
  add_foreign_key "harvests", "plantings"
  add_foreign_key "job_idea_dismissals", "members"
  add_foreign_key "jobs", "crop_job_steps", on_delete: :nullify
  add_foreign_key "mailboxer_conversation_opt_outs", "mailboxer_conversations", column: "conversation_id", name: "mb_opt_outs_on_conversations_id"
  add_foreign_key "mailboxer_notifications", "mailboxer_conversations", column: "conversation_id", name: "notifications_on_conversation_id"
  add_foreign_key "mailboxer_receipts", "mailboxer_notifications", column: "notification_id", name: "receipts_on_notification_id"
  add_foreign_key "member_dismissals", "members"
  add_foreign_key "member_dismissals", "members", column: "dismissed_id"
  add_foreign_key "messages", "conversations", on_delete: :cascade
  add_foreign_key "messages", "members", column: "sender_id", on_delete: :cascade
  add_foreign_key "oauth_access_grants", "members", column: "resource_owner_id"
  add_foreign_key "oauth_access_grants", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_tokens", "members", column: "resource_owner_id"
  add_foreign_key "oauth_access_tokens", "oauth_applications", column: "application_id"
  add_foreign_key "observations", "members", column: "author_id"
  add_foreign_key "observations", "plantings"
  add_foreign_key "photo_associations", "crops"
  add_foreign_key "photo_associations", "photos"
  add_foreign_key "planting_conditions", "plantings"
  add_foreign_key "planting_histories", "plantings"
  add_foreign_key "planting_seedlings", "plantings", on_delete: :cascade
  add_foreign_key "plantings", "alternate_names", on_delete: :nullify
  add_foreign_key "plantings", "plantings", column: "source_planting_id"
  add_foreign_key "plantings", "seeds", column: "parent_seed_id", name: "parent_seed", on_delete: :nullify
  add_foreign_key "plants", "plantings"
  add_foreign_key "posts", "photos", column: "card_photo_id", on_delete: :nullify
  add_foreign_key "reminder_events", "members", on_delete: :cascade
  add_foreign_key "seeds", "plantings", column: "parent_planting_id", name: "parent_planting", on_delete: :nullify
  add_foreign_key "stall_seeds", "seeds"
  add_foreign_key "stall_seeds", "stalls"
  add_foreign_key "stalls", "members"
end

# frozen_string_literal: true

class AllowPhotosFromSharedImageUrls < ActiveRecord::Migration[8.1]
  def change
    # Photos belong to members; the same licensed Open Products Facts image can
    # be attached to different members' seed packets with separate credits.
    remove_index :photos, :fullsize_url
    remove_index :photos, :thumbnail_url
    add_index :photos, :fullsize_url
    add_index :photos, :thumbnail_url
  end
end

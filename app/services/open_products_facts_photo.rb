# frozen_string_literal: true

require 'stringio'
require 'zlib'

# Save a seed packet image from Open Products Facts, retaining the
# original product page and image licence on the Photo itself. Image metadata
# comes from their API, never from parameters supplied by the browser.
class OpenProductsFactsPhoto
  class Unavailable < StandardError; end

  BASE_URL = 'https://world.openproductsfacts.org'
  IMAGE_HOST = 'images.openproductsfacts.org'
  OCR_BASE_URL = 'https://openfoodfacts-images.s3.eu-west-3.amazonaws.com'
  LICENSE_URL = 'https://creativecommons.org/licenses/by-sa/3.0/deed.en'

  def initialize(seed, connection: nil, ocr_connection: nil)
    @seed = seed
    @connection = connection || Faraday.new(url: BASE_URL, request: { timeout: 5, open_timeout: 3 })
    @ocr_connection = ocr_connection || Faraday.new(url: OCR_BASE_URL, request: { timeout: 5, open_timeout: 3 })
  end

  def available_photos
    product = fetch_product
    images = product['images']
    return [] unless images.is_a?(Hash)

    imported = @seed.photos.where(source: 'Open Products Facts').pluck(:source_id)
    images.filter_map do |id, image|
      next unless image_available?(id, image)
      next if imported.include?(source_id(id))
      next if %w(front back).any? { |side| imported.include?(source_id(side)) && selected_image_id(images, side) == id }

      { id:, thumbnail_url: raw_image_url(id, image['sizes'].key?('100') ? '100' : '400'),
        label: %w(front back).find { |side| selected_image_id(images, side) == id } }
    end.sort_by { |photo| photo[:id].to_i }
  end

  def refresh_ocr!(photo)
    return false unless photo.source == 'Open Products Facts' && photo.source_id.to_s.start_with?("#{@seed.barcode}:")

    image_id = photo.source_id.delete_prefix("#{@seed.barcode}:")
    unless image_id.match?(/\A\d+\z/)
      return false unless %w(front back).include?(image_id)

      images = fetch_product['images']
      return false unless images.is_a?(Hash)

      image_id = selected_image_id(images, image_id)
    end
    text = fetch_ocr_text(image_id)
    return false unless text

    photo.update!(ocr_text: text)
    true
  rescue Unavailable
    false
  end

  def import!(side: 'front', image_id: nil)
    @seed.with_lock do
      raise Unavailable unless %w(front back).include?(side) && (image_id.nil? || image_id.to_s.match?(/\A\d+\z/))

      id = image_id&.to_s
      photo_source_id = source_id(id || side)
      existing = @seed.photos.find_by(source: 'Open Products Facts', source_id: photo_source_id)
      return existing if existing

      product = fetch_product
      images = product.fetch('images', {})
      if id
        image = images[id] if images.is_a?(Hash)
        raise Unavailable unless image_available?(id, image)

        thumbnail_url = raw_image_url(id, image['sizes'].key?('100') ? '100' : '400')
        fullsize_url = raw_image_url(id)
        label = %w(front back).find { |kind| selected_image_id(images, kind) == id }
      else
        thumbnail_url = product["image_#{side}_small_url"]
        selected_url = product["image_#{side}_url"]
        selected = images.find do |key, image|
          key.start_with?("#{side}_") && image.is_a?(Hash) && image['sizes'].is_a?(Hash) && image['sizes'].key?('full') &&
            selected_url.to_s.end_with?("/#{key}.#{image['rev']}.400.jpg")
        end if images.is_a?(Hash)
        raise Unavailable unless selected && valid_image_url?(selected_url)

        # The API's image_*_url points to a 400px preview. The selected image
        # has a corresponding full-resolution version at the same revision.
        fullsize_url = selected_url.sub(/\.400\.jpg\z/, '.full.jpg')
        raise Unavailable if fullsize_url == selected_url
        label = side
        id = selected.last['imgid'].to_s
      end
      raise Unavailable unless valid_image_url?(thumbnail_url) && valid_image_url?(fullsize_url)

      photo = Photo.create!(owner: @seed.owner, source: 'Open Products Facts', source_id: photo_source_id,
                            title: product['product_name'].presence || "#{@seed.crop.name} seed packet",
                            thumbnail_url:, fullsize_url:, link_url: product_url,
                            author_name: 'Open Products Facts contributors', author_url: product_url,
                             license_name: 'CC BY-SA 3.0', license_url: LICENSE_URL,
                             ocr_text: fetch_ocr_text(id))
      @seed.photo_associations.create!(photo:, label:)
      photo
    end
  end

  private

  def source_id(side)
    "#{@seed.barcode}:#{side}"
  end

  def selected_image_id(images, side)
    images.find { |key, image| key.start_with?("#{side}_") && image.is_a?(Hash) && image['imgid'] }&.last&.dig('imgid')&.to_s
  end

  def image_available?(id, image)
    id.to_s.match?(/\A\d+\z/) && image.is_a?(Hash) && image['sizes'].is_a?(Hash) &&
      image['sizes'].key?('full') && (image['sizes'].key?('100') || image['sizes'].key?('400'))
  end

  def raw_image_url(id, size = nil)
    # Open Products Facts stores original uploads as /<id>.jpg; only the
    # numbered .100/.400 variants are thumbnails.
    code = @seed.barcode.to_s.rjust(13, '0')
    raise Unavailable unless code.match?(/\A\d{13}\z/)

    "https://#{IMAGE_HOST}/images/products/#{code[0, 3]}/#{code[3, 3]}/#{code[6, 3]}/#{code[9, 4]}/#{id}#{".#{size}" if size}.jpg"
  end

  def fetch_ocr_text(id)
    return unless id.to_s.match?(/\A\d+\z/)

    path = URI.parse(raw_image_url(id)).path.sub(%r{\A/images/products/}, '/data/').sub(/\.jpg\z/, '.json.gz')
    response = @ocr_connection.get(path)
    return unless response.success?

    text = JSON.parse(Zlib::GzipReader.new(StringIO.new(response.body)).read).dig('fullTextAnnotation', 'text')
    text if text.is_a?(String) && text.length <= 20_000
  rescue Faraday::Error, Zlib::Error, JSON::ParserError, TypeError
    nil
  end

  def product_url
    "#{BASE_URL}/product/#{ERB::Util.url_encode(@seed.barcode)}"
  end

  def fetch_product
    raise Unavailable if @seed.barcode.blank?

    response = @connection.get("/api/v2/product/#{ERB::Util.url_encode(@seed.barcode)}.json", fields: 'product_name,image_front_url,image_front_small_url,image_back_url,image_back_small_url,images')
    raise Unavailable unless response.success?

    data = JSON.parse(response.body)
    raise Unavailable unless data['status'] == 1 && data['product'].is_a?(Hash)

    data['product']
  rescue Faraday::Error, JSON::ParserError
    raise Unavailable
  end

  def valid_image_url?(value)
    uri = URI.parse(value.to_s)
    uri.scheme == 'https' && uri.host == IMAGE_HOST && uri.path.start_with?('/images/products/') && uri.userinfo.nil?
  rescue URI::InvalidURIError
    false
  end
end

# frozen_string_literal: true

# Save a seed packet image from Open Products Facts, retaining the
# original product page and image licence on the Photo itself. Image metadata
# comes from their API, never from parameters supplied by the browser.
class OpenProductsFactsPhoto
  class Unavailable < StandardError; end

  BASE_URL = 'https://world.openproductsfacts.org'
  IMAGE_HOST = 'images.openproductsfacts.org'
  LICENSE_URL = 'https://creativecommons.org/licenses/by-sa/3.0/deed.en'

  def initialize(seed, connection: nil)
    @seed = seed
    @connection = connection || Faraday.new(url: BASE_URL, request: { timeout: 5, open_timeout: 3 })
  end

  def import!(side: 'front')
    @seed.with_lock do
      raise Unavailable unless %w(front back).include?(side)

      existing = @seed.photos.find_by(source: 'Open Products Facts', source_id: source_id(side))
      return existing if existing

      product = fetch_product
      thumbnail_url = product["image_#{side}_small_url"]
      selected_url = product["image_#{side}_url"]
      images = product.fetch('images', {})
      selected = images.find do |key, image|
        key.start_with?("#{side}_") && image.is_a?(Hash) && image.dig('sizes', 'full').present? &&
          selected_url.to_s.end_with?("/#{key}.#{image['rev']}.400.jpg")
      end if images.is_a?(Hash)
      raise Unavailable unless selected && valid_image_url?(selected_url)

      # The API's image_*_url points to a 400px preview. The selected image
      # has a corresponding full-resolution version at the same revision.
      fullsize_url = selected_url.sub(/\.400\.jpg\z/, '.full.jpg')
      raise Unavailable if fullsize_url == selected_url
      raise Unavailable unless valid_image_url?(thumbnail_url) && valid_image_url?(fullsize_url)

      photo = Photo.create!(owner: @seed.owner, source: 'Open Products Facts', source_id: source_id(side),
                            title: product['product_name'].presence || "#{@seed.crop.name} seed packet",
                            thumbnail_url:, fullsize_url:, link_url: product_url,
                            author_name: 'Open Products Facts contributors', author_url: product_url,
                            license_name: 'CC BY-SA 3.0', license_url: LICENSE_URL)
      @seed.photo_associations.create!(photo:, label: side)
      photo
    end
  end

  private

  def source_id(side)
    "#{@seed.barcode}:#{side}"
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

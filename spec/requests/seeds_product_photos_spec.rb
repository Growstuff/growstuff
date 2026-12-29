# frozen_string_literal: true

require 'rails_helper'
require 'stringio'
require 'zlib'

describe 'Importing seed packet photos from Open Products Facts' do
  include Devise::Test::IntegrationHelpers

  let(:member) { create(:member) }
  let(:seed) { create(:seed, owner: member, barcode: '0681131094924') }
  let(:product) do
    {
      status: 1, product: {
        product_name: 'Seed packet',
        image_front_small_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/front_en.3.200.jpg',
        image_front_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/front_en.3.400.jpg',
        image_back_small_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/back_en.2.200.jpg',
        image_back_url: 'https://images.openproductsfacts.org/images/products/068/113/109/4924/back_en.2.400.jpg',
        images: {
          '1' => { sizes: { '100' => {}, '400' => {} } },
          '2' => { sizes: { '100' => {}, '400' => {} } },
          '3' => { sizes: { '100' => {}, '400' => {}, 'full' => {} } },
          'front_en' => { imgid: '1', rev: '3', sizes: { full: {} } },
          'back_en' => { imgid: '2', rev: '2', sizes: { full: {} } }
        }
      }
    }
  end
  let(:connection) { instance_double(Faraday::Connection) }
  let(:response_from_provider) { instance_double(Faraday::Response, success?: true, body: product.to_json) }
  let(:ocr_connection) { instance_double(Faraday::Connection) }
  let(:ocr_response) { instance_double(Faraday::Response, success?: false) }

  before do
    allow(Faraday).to receive(:new).and_call_original
    allow(Faraday).to receive(:new).with(url: 'https://world.openproductsfacts.org', request: { timeout: 5, open_timeout: 3 }).and_return(connection)
    allow(Faraday).to receive(:new).with(url: 'https://openfoodfacts-images.s3.eu-west-3.amazonaws.com', request: { timeout: 5, open_timeout: 3 }).and_return(ocr_connection)
    allow(connection).to receive(:get).and_return(response_from_provider)
    allow(ocr_connection).to receive(:get).and_return(ocr_response)
    sign_in member
  end

  def import_photo(**body)
    post import_product_photo_seed_path(seed, format: :json), params: body.to_json,
                                                       headers: { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }
  end

  context 'when importing the front photo' do
    before { import_photo }

    it('creates the photo') { expect(response).to have_http_status(:created) }
    it('attaches a photo labelled front') { expect(seed.photo_associations.last.label).to eq('front') }
    it('credits Open Products Facts contributors') { expect(seed.photos.last.author_name).to eq('Open Products Facts contributors') }
    it('links to the original product') { expect(seed.photos.last.link_url).to eq('https://world.openproductsfacts.org/product/0681131094924') }
    it('retains the original licence') { expect(seed.photos.last.license_url).to eq('https://creativecommons.org/licenses/by-sa/3.0/deed.en') }
    it('saves the full-resolution image') { expect(seed.photos.last.fullsize_url).to end_with('/front_en.3.full.jpg') }
  end

  it('does not duplicate the front photo on a retry') do
    import_photo
    expect { import_photo }.not_to change { seed.photos.count }
  end

  it('imports a selected rear image with its label') do
    import_photo(side: 'back')
    expect(seed.photo_associations.last.label).to eq('back')
  end

  it('saves the full-resolution rear image') do
    import_photo(side: 'back')
    expect(seed.photos.last.fullsize_url).to end_with('/back_en.2.full.jpg')
  end

  it('lists additional images for the picker') do
    get product_photos_seed_path(seed, format: :json)
    expect(response.parsed_body['photos']).to include(hash_including('id' => '3'))
  end

  it('imports an additional image at its original resolution') do
    import_photo(image_id: '3')
    expect(seed.photos.last.fullsize_url).to eq('https://images.openproductsfacts.org/images/products/068/113/109/4924/3.jpg')
  end

  context 'when OCR data exists for an original image' do
    let(:ocr_response) do
      data = StringIO.new
      Zlib::GzipWriter.wrap(data) { |gzip| gzip.write({ fullTextAnnotation: { text: 'Packet label' } }.to_json) }
      instance_double(Faraday::Response, success?: true, body: data.string)
    end

    it('stores the OCR text for a selected photo') do
      import_photo(image_id: '3')
      expect(seed.photos.last.ocr_text).to eq('Packet label')
    end

    it('fetches OCR for the original image behind a front selection') do
      import_photo
      expect(ocr_connection).to have_received(:get).with('/data/068/113/109/4924/1.json.gz')
    end
  end

  it('imports the photo when OCR data is unavailable') do
    import_photo(image_id: '3')
    expect(response).to have_http_status(:created)
  end

  context 'when managing imported packet text' do
    let(:photo) { seed.photos.last }

    before { import_photo(image_id: '3') }

    it('prevents an ordinary member from clearing OCR text') do
      imported_photo = photo
      sign_in create(:member)
      delete clear_ocr_photo_path(imported_photo), headers: { 'ACCEPT' => 'application/json' }
      expect(response).to have_http_status(:forbidden)
    end

    it('prevents an ordinary member from re-fetching OCR text') do
      imported_photo = photo
      sign_in create(:member)
      post refresh_ocr_photo_path(imported_photo), headers: { 'ACCEPT' => 'application/json' }
      expect(response).to have_http_status(:forbidden)
    end

    context 'when signed in as a crop wrangler' do
      before { sign_in create(:crop_wrangling_member) }

      it('clears OCR text') do
        photo.update!(ocr_text: 'Old text')
        delete clear_ocr_photo_path(photo)
        expect(photo.reload.ocr_text).to be_nil
      end

      it('re-fetches OCR text from the original image') do
        data = StringIO.new
        Zlib::GzipWriter.wrap(data) { |gzip| gzip.write({ fullTextAnnotation: { text: 'Fresh text' } }.to_json) }
        allow(ocr_connection).to receive(:get).and_return(instance_double(Faraday::Response, success?: true, body: data.string))
        post refresh_ocr_photo_path(photo)
        expect(photo.reload.ocr_text).to eq('Fresh text')
      end

      it('retains existing text when re-fetching fails') do
        photo.update!(ocr_text: 'Old text')
        post refresh_ocr_photo_path(photo)
        expect(photo.reload.ocr_text).to eq('Old text')
      end
    end
  end

  it('rejects an image ID missing from the provider response') do
    import_photo(image_id: '4')
    expect(response).to have_http_status(:unprocessable_content)
  end

  it('rejects a selected image without a full-size version') do
    product[:product][:images]['back_en'][:sizes].delete(:full)
    allow(connection).to receive(:get).and_return(instance_double(Faraday::Response, success?: true, body: product.to_json))
    import_photo(side: 'back')
    expect(response).to have_http_status(:unprocessable_content)
  end

  it('rejects an unsupported photo side') do
    import_photo(side: 'other')
    expect(response).to have_http_status(:unprocessable_content)
  end

  context 'when the viewer does not own the seed' do
    before { sign_in create(:member) }

    it('cannot import a photo') do
      expect { import_photo }.not_to change(Photo, :count)
    end

    it('rejects the import request') do
      import_photo
      expect(response).to have_http_status(:forbidden)
    end

    it('cannot load the other-photo picker') do
      get product_photos_seed_path(seed, format: :json)
      expect(response).to have_http_status(:forbidden)
    end

  end
end
